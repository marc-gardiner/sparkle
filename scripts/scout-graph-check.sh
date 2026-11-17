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
#   scout-graph-check.sh [--root <dir>] <graph-file>
#   scout-graph-check.sh [--root <dir>] --drift <slug> <graph-file>
#
#     --root <dir>     the repository the task files live in (default: the git
#                      top level of the current directory). Needed because the
#                      graph file may be a copy materialized from a branch tip
#                      (`git show <metadata_branch>:.sparkle/roadmap/<feat>.md`).
#     --drift <slug>   MODE SELECTION, not an override: re-measure one task and
#                      report how far its files have moved since Scout measured
#                      them. Report-only, always exit 0: nothing acts on it and
#                      no tolerance is set.
#
# ERROR checks (any one fails the gate):
#   tasks            the frontmatter has a non-empty `tasks:` list
#   shape            every line of the list is `  - key: value` or `    key: value`
#                    and no value starts, unquoted, with a character YAML reads as syntax (a backtick, @, %,
#                    !, &, *, | or >): a quoted value reads the same in every reader
#   fields           every task has every required field in taxonomy://SCOUT_TASK_FIELDS,
#                    no field outside its required and optional ones, and no field twice
#   values           model and effort are in their closed sets; type is one of
#                    the TYPE VALUES, read through scripts/lib/task-branch.sh, the
#                    one reader of the task-branch prefixes, so a type the gate
#                    passes is a branch commit-guard's workers-dispatched check runs on; slug
#                    follows context/slug-rules.md; the numeric fields are
#                    whole numbers; blocked_by, files and repro are inline [lists]
#                    and files is not empty
#   slugs            no two tasks share a slug
#   blocked-by       every blocked_by entry names another task in this file
#   loop             no task is blocked, directly or indirectly, by itself
#   budget           est_context_tokens is at or under the model's budget:
#                    `context_budget_<model>` in the .sparkle/sparkle-config.md on
#                    origin/HEAD, the remote's default branch, default 400000 (40% of
#                    the 1M window every 5.5 model has —
#                    https://platform.claude.com/docs/en/about-claude/models/overview).
#                    Never the working tree's or the branch's own copy: a task branch
#                    could raise its own budget there (docs/quality-programme-design.md
#                    § Scout's context budget comes from origin/HEAD). No config on origin/HEAD, or no origin remote at all, is the
#                    default. An origin remote with no origin/HEAD is exit 2, with the
#                    fix `git remote set-head origin --auto`. A budget that is set but
#                    is not a whole number is exit 2. The `budgets` line says where the
#                    budgets were read from
#   floor            est_context_tokens is at least measured_tokens; a session
#                    that must read its files cannot use less than their size
#   measured         measured_tokens, dependents and covering_tests equal what
#                    scripts/scout-measure.sh reports for the task's files NOW.
#                    This is what makes the numbers measured rather than typed.
#                    Run the gate when Scout writes the graph; once a task has
#                    started, earlier tasks will have moved its files, so later
#                    checks use --drift.
#
# The step list (ROADMAP.md Phase 100). Every task runs the steps in `steps` and
# skips the ones in `dropped`, each with a one-line reason. The closed sets are
# STEP VALUES and QUALITY STEP VALUES in taxonomy://SCOUT_TASK_FIELDS. The quality
# steps (tests-first, verifier, standards, adversarial) are parts of `build`.
#   steps            steps and dropped are inline [lists]; every step in them is
#                    in the closed set; no step is listed twice or both kept and
#                    dropped
#   reason           every dropped step carries a reason: `step: why`, entries
#                    joined by `;`
#   quality-reason   a dropped quality step carries a reason too. Separate from
#                    the `reason` check because this is the exception the human approves in its
#                    own marked row (context/scout.md § Approval). Needs no reason when
#                    `build` itself is dropped: the reason for that covers it.
#   accounted        every step is kept or dropped. A step in neither is dropped
#                    without a word, which is the thing the reasons exist to stop.
#                    The quality steps are exempt when `build` is dropped. `close` is never
#                    dropped: a task is done only when its close-out is on the metadata
#                    branch, and only `close` writes it.
#   needs-build      no quality step is kept while `build` is dropped
#   quality          the project's quality topology, when it has one, passes
#                    scripts/quality-topology-check.sh. Its `enforce` check refuses a dimension
#                    set to enforce that nothing checks, so the plan is refused before
#                    any code is written, for a task that drops spec as for one that
#                    keeps it (taxonomy-lint.sh's verification-method check asks again at /sparkle:spec). The
#                    topology is the metadata branch's .sparkle/quality.md (origin/HEAD's
#                    when its config names none), through lib/metadata-branch.sh's
#                    mb_base_quality into a temp file, the one reader every quality.md
#                    consumer uses. Never the working tree's or the branch's own copy: a task
#                    branch could switch a dimension off there and be checked against its
#                    own edit (docs/quality-programme-design.md § Scout's quality check reads). No quality.md
#                    there is nothing to check. No origin remote at all reads the
#                    working tree's quality.md, as commit-guard's lenses-delivered check does (docs/quality-programme-design.md § A change is judged by the base's quality rules): a project
#                    with no remote has no default branch. An origin remote with no
#                    origin/HEAD is exit 2, with the fix `git remote set-head origin
#                    --auto`. There is no --quality flag: a caller could hand the quality check a file
#                    of its own. The `quality` line says which copy was checked. The fix
#                    is the human's, in quality.md on the metadata branch, not Scout's in
#                    the graph.
#   criteria         every success criterion is covered. The feature file may carry a
#                    `success_criteria:` list beside `tasks:`, one `  - SC-<n>: <text>` line
#                    each (ids unique); every task carries `covers`, an inline list of the
#                    ids it delivers. When the file has the list: every id in it is in some
#                    task's `covers`, and every id a `covers` names is in the list. When the
#                    file has no list (a request with no feature spec): every `covers` must
#                    be []. Nothing else says which task delivers which criterion, so an
#                    uncovered one is a criterion nobody will build.
#   parallel         `max_parallel`, a column-0 key beside `tasks:`, says how many tasks may
#                    be built at the same time. It is a positive whole number (1, 2, 3, ...,
#                    no 0, no sign, no leading zero) and appears at most once. Absent means 1:
#                    one task at a time. scripts/scout-ready.sh prints no `together` group
#                    larger than it. The `parallel` line says what the gate read.
#   repro            a task that drops `spec` with the reason "a failing test defines done"
#                    names that test: a non-empty `repro:` list. It also keeps `tests-first`,
#                    because commit-guard.sh's `tests-proven` check is what proves the test failed before the
#                    fix and passed after it, and it asks only a task that keeps that step.
#                    The gate checks the field; it cannot run the test. A task that keeps
#                    `spec` may carry `repro:` too.
#   (verify) `verify` is dropped like any step, with a reason (the `reason` check). A dropped `verify`
#                    is the second thing only a human may approve; see the approval line.
# On PASS the gate also prints one `note` line per dropped quality step, and one per
# dropped `verify`, so the row the human approves is copied from the script and never typed.
#
# The approval line (ROADMAP.md Phase 100, D4). On PASS the gate prints exactly one of
#   approval  silent    the graph is ONE task and drops no quality step (nor `build`,
#                       which takes them with it) and keeps `verify`: nothing is left for a
#                       human to approve, so the caller saves it and prints the steps
#                       without asking
#   approval  required  more than one task (the split is the human's to approve), or a
#                       quality step is dropped (D3: approved in its own marked row), or
#                       `verify` is dropped (ROADMAP.md Phase 101: /sparkle:close accepts the
#                       graph's reason in place of a verify report, so a model cannot waive
#                       verify on its own say-so)
#                       or `max_parallel` is above 1 (several tasks may run at once, and that
#                       is the human's to allow)
# so whether to ask is this script's answer, not the model's.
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
TOPO="$SCRIPT_DIR/quality-topology-check.sh"
DEFAULT_BUDGET=400000

ROOT=""; DRIFT=""; GRAPH=""
while [ $# -gt 0 ]; do
  case "$1" in
    --root)   [ $# -ge 2 ] || die "--root requires a directory"; ROOT="$2"; shift 2 ;;
    --drift)  [ $# -ge 2 ] || die "--drift requires a task slug"; DRIFT="$2"; shift 2 ;;
    --*) die "unknown flag '$1' — the flags are --root and --drift, and this gate has no override flags (the context budgets and the quality topology are read from origin/HEAD, so there is no --config and no --quality)" ;;
    *) [ -z "$GRAPH" ] || die "one graph file only (got '$GRAPH' and '$1')"; GRAPH="$1"; shift ;;
  esac
done

[ -n "$GRAPH" ] || die "usage: scout-graph-check.sh [--root <dir>] [--drift <slug>] <graph-file>"
[ -f "$GRAPH" ] || die "graph file not found: $GRAPH"
if [ -z "$ROOT" ]; then
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository; pass --root"
fi
[ -d "$ROOT" ] || die "--root is not a directory: $ROOT"

# shellcheck source=lib/taxonomy-sets.sh
. "$SCRIPT_DIR/lib/taxonomy-sets.sh"
# shellcheck source=lib/metadata-branch.sh
. "$SCRIPT_DIR/lib/metadata-branch.sh"
taxonomy_load "$TAXONOMY" "scout-graph-check" SCOUT_FIELDS SCOUT_OPTIONAL_FIELDS SCOUT_STEPS \
  SCOUT_QUALITY_STEPS SCOUT_MODELS SCOUT_EFFORTS || exit 2
# shellcheck disable=SC2034  # read by lib/task-branch.sh, sourced next
TB_TAXONOMY="$TAXONOMY"
# shellcheck source=lib/task-branch.sh
. "$SCRIPT_DIR/lib/task-branch.sh"
tb_load || die "$TB_WHY"

# --- parse ------------------------------------------------------------------
#
# A strict subset of YAML, read by awk so the gate needs nothing installed. The
# parser is shared with scripts/scout-ready.sh: scripts/lib/scout-graph-parse.awk.
parse() { awk -f "$SCRIPT_DIR/lib/scout-graph-parse.awk" "$GRAPH"; }

declare -A VAL LINE_OF SC_LINE SC_TEXT
MP_VALUES=(); MP_LINES=()
SC_IDS=()
SC_PROBLEMS=()
FAILS=()
NOTES=()
QUALITY_DROPPED=0
VERIFY_DROPPED=0
fail() { FAILS+=("$1"); }
N=0
NOFM=0

while IFS=$'\t' read -r kind a b c d; do
  case "$kind" in
    NOFM) NOFM=1 ;;
    BAD)  hint=""; [[ "$b" == -* ]] && hint=" — indent the list two spaces under 'tasks:'"
          fail "shape           line $a: cannot read '$b' (expected '  - key: value' or '    key: value')$hint" ;;
    BARE) fail "shape           line $a: '${b#"${b%%[![:space:]]*}"}' has an unquoted value that starts with a character YAML reads as syntax — put the value in double quotes" ;;
    SC)
      if [ -n "${SC_LINE[$b]+x}" ]; then
        SC_PROBLEMS+=("$b is listed twice in success_criteria (lines ${SC_LINE[$b]} and $a)")
      else
        SC_IDS+=("$b"); SC_LINE[$b]="$a"; SC_TEXT[$b]="$c"
      fi ;;
    SCBAD) hint=""; [[ "$b" == -* ]] && hint=" — indent the list two spaces under 'success_criteria:'"
           SC_PROBLEMS+=("success_criteria line $a: cannot read '$b' (expected '  - SC-<n>: text')$hint") ;;
    MP)   MP_LINES+=("$a"); MP_VALUES+=("$b") ;;
    F)
      [ "$a" -gt "$N" ] && N="$a"
      if [ -n "${LINE_OF[$a:$c]+x}" ]; then
        fail "fields          task $a: '$c' appears twice (lines ${LINE_OF[$a:$c]} and $b)"
      else
        VAL[$a:$c]="$d"; LINE_OF[$a:$c]="$b"
      fi ;;
  esac
done < <(parse)

[ "$NOFM" = 1 ] && fail "tasks           no frontmatter: the file must open with a '---' line"
[ "$N" -gt 0 ] || [ "$NOFM" = 1 ] || fail "tasks           no tasks: the frontmatter has no non-empty 'tasks:' list"

# list_items <inline-list> — one item per line; nothing for []. Returns 1 when
# the value is not an inline list at all. One pair of matching quotes is taken
# off each item: `["src/a.ts"]` is YAML's quoted spelling of `[src/a.ts]`, and a
# path that kept its quotes measured as a new, 0-token file and passed the `measured` check
# (bug hunt 2026-11-06, BUG-201).
list_items() {
  local v="$1"
  [[ "$v" == \[*\] ]] || return 1
  v="${v#[}"; v="${v%]}"
  printf '%s' "$v" | tr ',' '\n' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' \
    | sed -E "s/^\"(.*)\"\$/\\1/; s/^'(.*)'\$/\\1/" | grep -v '^$' || true
  return 0
}

is_int() { [[ "$1" =~ ^[0-9]+$ ]]; }

is_stage()   { taxonomy_in_list "$1" SCOUT_STEPS; }
is_quality() { taxonomy_in_list "$1" SCOUT_QUALITY_STEPS; }
is_step()    { is_stage "$1" || is_quality "$1"; }

# trim <text> — without leading or trailing whitespace.
trim() { local v="$1"; v="${v#"${v%%[![:space:]]*}"}"; printf '%s' "${v%"${v##*[![:space:]]}"}"; }

slug_of() { printf '%s' "${VAL[$1:slug]:-task $1}"; }

# config_budget <model> — sets MB_BUDGET to context_budget_<model> from origin/HEAD's
# sparkle-config.md, read by lib/metadata-branch.sh's mb_budget (the template's
# `- **key**: value` or a plain `key: value`; quotes, a comment and `,`/`_` separators
# allowed), and BUDGETS_FROM to where it came from. Dies (exit 2) when it is set but is not
# a whole number (BUG-202), or when there is an origin remote but no origin/HEAD (docs/quality-programme-design.md § Scout's context budget comes from origin/HEAD).
BUDGETS_FROM=""
config_budget() {
  mb_budget "$ROOT" "$1" "$DEFAULT_BUDGET" || die "$MB_WHY"
  BUDGETS_FROM=$MB_BUDGET_FROM
}

# quality_topology -- which quality.md the `quality` check reads (docs/quality-programme-design.md § Scout's quality check reads):
# the metadata branch's, written to a temp file by lib/metadata-branch.sh's mb_base_quality, the
# reader commit-guard's lenses-delivered check and the standards report check use, so they cannot disagree. Sets
# QUALITY (the file to check; empty when there is none), QLABEL (what the `quality` lines call it) and
# QUALITY_FROM (the `quality` line). Dies (exit 2) when there is an origin remote but no
# origin/HEAD, or the metadata branch is not there.
QUALITY=""; QLABEL=""; QUALITY_FROM=""; QTMP=""
trap '[ -z "$QTMP" ] || rm -f "$QTMP"' EXIT
quality_topology() {
  local id rc
  QTMP=$(mktemp "${TMPDIR:-/tmp}/scout-graph-quality.XXXXXX") || die "cannot make a temp file"
  mb_base_quality "$ROOT" "$QTMP"; rc=$?
  case "$rc" in
    0) id=$MB_QUALITY_AT
       if git -C "$ROOT" cat-file -e "$id:.sparkle/quality.md" 2>/dev/null; then
         QUALITY=$QTMP; QLABEL="${MB_QUALITY_FROM%%, which*}'s .sparkle/quality.md"
         QUALITY_FROM="read from $QLABEL"
       else
         QUALITY_FROM="none: ${MB_QUALITY_FROM%%, which*} has no .sparkle/quality.md, so the quality check has nothing to check"
       fi ;;
    1) if [ -f "$ROOT/.sparkle/quality.md" ]; then
         QUALITY="$ROOT/.sparkle/quality.md"; QLABEL=$QUALITY
         QUALITY_FROM="the working tree's $QLABEL: there is no origin remote, so there is no default branch to read it from"
       else
         QUALITY_FROM="none: there is no origin remote, and the working tree has no .sparkle/quality.md"
       fi ;;
    *) die "$MB_WHY" ;;
  esac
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
  [ -n "$now_t" ] || die "scout-measure.sh could not measure the files of '$DRIFT'"
  rec_t="${VAL[$idx:measured_tokens]:-0}"
  is_int "$rec_t" || rec_t=0
  if [ "$rec_t" -gt 0 ]; then pct=$(( (now_t - rec_t) * 100 / rec_t )); else pct="n/a"; fi
  printf 'drift: %s\n' "$DRIFT"
  printf '  measured_tokens  recorded %s  now %s  change %s%%\n' "$rec_t" "$now_t" "$pct"
  printf '  dependents       recorded %s  now %s\n' "${VAL[$idx:dependents]:-?}" "$now_d"
  printf '  covering_tests   recorded %s  now %s\n' "${VAL[$idx:covering_tests]:-?}" "$now_c"
  printf 'report only: no tolerance is set\n'
  exit 0
fi

# --- per-task checks ----------------------------------------------------------

declare -A SLUG_AT
for ((i = 1; i <= N; i++)); do
  s=$(slug_of "$i")

  # fields: every required field present, nothing else.
  for f in "${SCOUT_FIELDS[@]}"; do
    [ -n "${LINE_OF[$i:$f]+x}" ] || fail "fields          $s: missing '$f'"
  done
  for k in "${!LINE_OF[@]}"; do
    [ "${k%%:*}" = "$i" ] || continue
    f="${k#*:}"
    taxonomy_in_list "$f" SCOUT_FIELDS || taxonomy_in_list "$f" SCOUT_OPTIONAL_FIELDS \
      || fail "fields          $s: unknown field '$f' (line ${LINE_OF[$k]}) — expected one of: $(taxonomy_join SCOUT_FIELDS), $(taxonomy_join SCOUT_OPTIONAL_FIELDS)"
  done

  # values.
  v="${VAL[$i:slug]:-}"
  if [ -n "$v" ] && ! [[ "$v" =~ ^[a-z0-9-]+$ && ${#v} -le 60 ]]; then
    fail "values          task $i: slug '$v' must be [a-z0-9-], at most 60 characters (context/slug-rules.md)"
  fi
  if [ -n "${LINE_OF[$i:type]+x}" ] && ! tb_is_type "${VAL[$i:type]}"; then
    fail "values          $s: type '${VAL[$i:type]}' is not one of: $(printf '%s' "$TB_TYPES" | tr '\n' ' ' | sed 's/ $//; s/ /, /g') (it names the branch, <type>/<slug>)"
  fi
  for pair in "model:SCOUT_MODELS" "effort:SCOUT_EFFORTS"; do
    f="${pair%%:*}"; set_name="${pair#*:}"
    [ -n "${LINE_OF[$i:$f]+x}" ] || continue
    taxonomy_in_list "${VAL[$i:$f]}" "$set_name" \
      || fail "values          $s: $f '${VAL[$i:$f]}' is not one of: $(taxonomy_join "$set_name")"
  done
  for f in est_context_tokens measured_tokens dependents covering_tests design_questions; do
    [ -n "${LINE_OF[$i:$f]+x}" ] || continue
    is_int "${VAL[$i:$f]}" || fail "values          $s: $f '${VAL[$i:$f]}' is not a whole number"
  done
  for f in blocked_by files covers repro; do
    [ -n "${LINE_OF[$i:$f]+x}" ] || continue
    list_items "${VAL[$i:$f]}" >/dev/null || fail "values          $s: $f must be an inline list like [a, b] (got '${VAL[$i:$f]}')"
  done
  if [ -n "${LINE_OF[$i:files]+x}" ] && [ -z "$(list_items "${VAL[$i:files]}" 2>/dev/null)" ]; then
    fail "values          $s: files is empty — Scout measures a task by its files"
  fi

  # slugs: unique slugs.
  if [ -n "$v" ]; then
    if [ -n "${SLUG_AT[$v]+x}" ]; then
      fail "slugs           '$v' is used by task ${SLUG_AT[$v]} and task $i"
    else
      SLUG_AT[$v]=$i
    fi
  fi

  # budget and floor.
  est="${VAL[$i:est_context_tokens]:-}"
  if is_int "$est" && taxonomy_in_list "${VAL[$i:model]:-}" SCOUT_MODELS; then
    config_budget "${VAL[$i:model]}"; budget=$MB_BUDGET
    [ "$est" -le "$budget" ] \
      || fail "budget          $s: est_context_tokens $est is over the ${VAL[$i:model]} budget of $budget — split the task"
  fi
  mt="${VAL[$i:measured_tokens]:-}"
  if is_int "$est" && is_int "$mt" && [ "$est" -lt "$mt" ]; then
    fail "floor           $s: est_context_tokens $est is under measured_tokens $mt — the session must at least read its files"
  fi
done

# The step checks (steps, reason, quality-reason, accounted, needs-build): the step list. Only read when both fields are there; a missing one is
# already a `fields` failure and a second message about it would only be noise.
check_steps() {
  local i="$1" s v st entry reason
  local -A kept=() drop=() why=()
  local -a parts=()
  s=$(slug_of "$i")
  [ -n "${LINE_OF[$i:steps]+x}" ] && [ -n "${LINE_OF[$i:dropped]+x}" ] || return 0
  local expected; expected="$(taxonomy_join SCOUT_STEPS), $(taxonomy_join SCOUT_QUALITY_STEPS)"

  v="${VAL[$i:steps]}"
  if ! list_items "$v" >/dev/null; then
    fail "steps           $s: steps must be an inline list like [spec, build] (got '$v')"
  else
    while IFS= read -r st; do
      [ -n "$st" ] || continue
      if ! is_step "$st"; then
        fail "steps           $s: steps has '$st', which is not a step — expected one of: $expected"
      elif [ -n "${kept[$st]+x}" ]; then
        fail "steps           $s: '$st' is listed twice in steps"
      else
        kept[$st]=1
      fi
    done < <(list_items "$v")
  fi

  v="${VAL[$i:dropped]}"
  if [[ "$v" != \[*\] ]]; then
    fail "steps           $s: dropped must be an inline list like [verify: a decision, no code] (got '$v')"
  else
    v="${v#[}"; v="${v%]}"
    IFS=';' read -r -a parts <<< "$v"
    for entry in "${parts[@]}"; do
      entry=$(trim "$entry")
      [ -n "$entry" ] || continue
      if [[ "$entry" == *:* ]]; then st=$(trim "${entry%%:*}"); reason=$(trim "${entry#*:}"); else st="$entry"; reason=""; fi
      if ! is_step "$st"; then
        fail "steps           $s: dropped has '$st', which is not a step — expected one of: $expected"
      elif [ -n "${drop[$st]+x}" ]; then
        fail "steps           $s: '$st' is dropped twice"
      elif [ -n "${kept[$st]+x}" ]; then
        fail "steps           $s: '$st' is both kept (in steps) and dropped"
      else
        drop[$st]=1; why[$st]="$reason"
      fi
    done
  fi

  local no_build=0
  [ -n "${drop[build]+x}" ] && no_build=1
  # Dropping `build` skips the quality steps with it, so it counts as dropping them for the
  # approval line at the end.
  [ "$no_build" = 1 ] && QUALITY_DROPPED=1
  for st in "${SCOUT_QUALITY_STEPS[@]}"; do [ -z "${drop[$st]+x}" ] || QUALITY_DROPPED=1; done
  [ -z "${drop[verify]+x}" ] || VERIFY_DROPPED=1

  for st in "${!drop[@]}"; do
    [ -n "${why[$st]}" ] && continue
    if is_quality "$st"; then
      [ "$no_build" = 1 ] || fail "quality-reason  $s: drops the quality step '$st' with no reason — a dropped quality step is approved only with its reason (write '$st: why')"
    else
      fail "reason          $s: drops '$st' with no reason (write '$st: why')"
    fi
  done

  for st in "${SCOUT_STEPS[@]}" "${SCOUT_QUALITY_STEPS[@]}"; do
    if is_quality "$st" && [ "$no_build" = 1 ]; then
      [ -z "${kept[$st]+x}" ] || fail "needs-build     $s: keeps the quality step '$st' but drops build, which it is part of"
      continue
    fi
    [ -n "${kept[$st]+x}" ] || [ -n "${drop[$st]+x}" ] \
      || fail "accounted       $s: '$st' is in neither steps nor dropped — keep it, or drop it with a reason (dropped entries are joined by ';', not ',')"
  done
  [ -z "${drop[close]+x}" ] \
    || fail "accounted       $s: drops 'close' — every task ends at close: its close-out is what marks the task done, so keep it"

  # repro: "a failing test defines done" names the test, and keeps the step that proves it.
  if [ -n "${drop[spec]+x}" ] && [[ "${why[spec]}" == *"a failing test defines done"* ]]; then
    [ -n "$(list_items "${VAL[$i:repro]:-}" 2>/dev/null)" ] \
      || fail "repro           $s: drops spec because a failing test defines done, but names no test — write repro: [<the test that fails today>], or keep spec"
    [ -z "${drop[tests-first]+x}" ] \
      || fail "repro           $s: drops spec because a failing test defines done, but drops tests-first — keep it: its failing run, then passing run, is what proves the test (commit-guard.sh's tests-proven check)"
  fi

  if [ "$no_build" = 0 ]; then
    for st in "${SCOUT_QUALITY_STEPS[@]}"; do
      [ -n "${drop[$st]+x}" ] && NOTES+=("note  DROPPED QUALITY STEP  $s  $st  ${why[$st]:-(no reason given)}")
    done
  fi
  [ -z "${drop[verify]+x}" ] || NOTES+=("note  DROPPED VERIFY  $s  ${why[verify]:-(no reason given)}")
  return 0
}

for ((i = 1; i <= N; i++)); do check_steps "$i"; done

# blocked-by: every blocked_by names another task. Edges feed the loop check.
EDGES=""
for ((i = 1; i <= N; i++)); do
  s=$(slug_of "$i")
  [ -n "${LINE_OF[$i:blocked_by]+x}" ] || continue
  while IFS= read -r dep; do
    [ -n "$dep" ] || continue
    if [ "$dep" = "${VAL[$i:slug]:-}" ]; then
      fail "loop            $s: blocked by itself"
    elif [ -z "${SLUG_AT[$dep]+x}" ]; then
      fail "blocked-by      $s: blocked_by names '$dep', which is not a task in this file"
    else
      EDGES+="$dep $s"$'\n'
    fi
  done < <(list_items "${VAL[$i:blocked_by]}" 2>/dev/null)
done

# loop: Kahn's algorithm — whatever cannot be ordered sits on a loop.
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
  [ -z "$stuck" ] || fail "loop            these tasks block each other in a loop: ${stuck% }"
fi

# measured: the measured fields were measured. Only worth asking of a task whose
# fields already parse; a broken entry has already failed above.
for ((i = 1; i <= N; i++)); do
  s=$(slug_of "$i")
  is_int "${VAL[$i:measured_tokens]:-x}" && is_int "${VAL[$i:dependents]:-x}" \
    && is_int "${VAL[$i:covering_tests]:-x}" || continue
  [ -n "$(list_items "${VAL[$i:files]:-}" 2>/dev/null)" ] || continue
  read -r now_t now_d now_c < <(measure_total "$i")
  if [ -z "$now_t" ]; then
    fail "measured        $s: scout-measure.sh could not measure its files (its message is above)"
    continue
  fi
  for pair in "measured_tokens:$now_t" "dependents:$now_d" "covering_tests:$now_c"; do
    f="${pair%%:*}"; now="${pair#*:}"
    [ "${VAL[$i:$f]}" = "$now" ] \
      || fail "measured        $s: $f is ${VAL[$i:$f]}, but scout-measure.sh reports $now — copy the script's numbers, do not type them"
  done
done

# criteria: every success criterion is covered, and every `covers` names a real one. A task whose
# covers is missing (`fields`) or not a list (`values`) has already failed and is skipped here. The
# ${arr[@]+...} spelling keeps an empty array from tripping `set -u` on older bash.
for p in ${SC_PROBLEMS[@]+"${SC_PROBLEMS[@]}"}; do fail "criteria        $p"; done
for id in ${SC_IDS[@]+"${SC_IDS[@]}"}; do
  [ -n "${SC_TEXT[$id]}" ] || fail "criteria        $id (line ${SC_LINE[$id]}) has no text"
done
declare -A COVERED_BY
for ((i = 1; i <= N; i++)); do
  s=$(slug_of "$i")
  [ -n "${LINE_OF[$i:covers]+x}" ] || continue
  while IFS= read -r c; do
    [ -n "$c" ] || continue
    if [ "${#SC_IDS[@]}" -eq 0 ] && [ "${#SC_PROBLEMS[@]}" -eq 0 ]; then
      fail "criteria        $s: covers names '$c', but the file has no success_criteria — covers must be [] (or list the criteria in success_criteria)"
    elif [ -z "${SC_LINE[$c]+x}" ]; then
      fail "criteria        $s: covers names '$c', which is not in success_criteria"
    else
      COVERED_BY[$c]=1
    fi
  done < <(list_items "${VAL[$i:covers]}" 2>/dev/null)
done
for id in ${SC_IDS[@]+"${SC_IDS[@]}"}; do
  [ -n "${COVERED_BY[$id]+x}" ] \
    || fail "criteria        $id is not covered by any task — add it to a task's covers (${SC_TEXT[$id]:-no text})"
done

# parallel: max_parallel is a positive whole number, written once. Absent is 1. The ${arr[@]+...}
# spelling keeps an empty array from tripping `set -u` on older bash.
MAXPAR=1
PARALLEL_FROM="1 (not set: one task at a time)"
if [ "${#MP_VALUES[@]}" -gt 1 ]; then
  fail "parallel        max_parallel is written ${#MP_VALUES[@]} times (lines $(printf '%s, ' "${MP_LINES[@]}" | sed 's/, $//')) — write it once"
elif [ "${#MP_VALUES[@]}" -eq 1 ]; then
  if [[ "${MP_VALUES[0]}" =~ ^[1-9][0-9]*$ ]]; then
    MAXPAR="${MP_VALUES[0]}"; PARALLEL_FROM="$MAXPAR (set in the file)"
  else
    fail "parallel        max_parallel '${MP_VALUES[0]}' (line ${MP_LINES[0]}) is not a positive whole number — write 1 for one task at a time, or 2, 3 ... for that many"
  fi
fi

# quality: the project's quality topology passes its own check. A dimension enforced
# with nothing to check it (the topology check's `enforce` rule) is refused here, when the plan is made, and not
# after the code is written. The metadata branch's quality.md (quality_topology); none, nothing to check.
quality_topology
if [ -n "$QUALITY" ]; then
  qout=$(bash "$TOPO" "$QUALITY" 2>&1); qrc=$?
  case "$qrc" in
    0) ;;
    1) qfails=$(printf '%s\n' "$qout" | grep '^FAIL  ') || qfails="FAIL  it failed and named no problem"
       while IFS= read -r l; do
         fail "quality         $QLABEL: ${l#FAIL  } — fix quality.md (the human's call), not the graph"
       done <<< "$qfails" ;;
    *) die "scripts/quality-topology-check.sh could not run on $QLABEL (exit $qrc): $qout" ;;
  esac
fi

# --- report -----------------------------------------------------------------

[ -z "$BUDGETS_FROM" ] || printf 'budgets   %s\n' "$BUDGETS_FROM"
printf 'quality   %s\n' "$QUALITY_FROM"
printf 'parallel  max_parallel %s\n' "$PARALLEL_FROM"
if [ "${#FAILS[@]}" -eq 0 ]; then
  printf 'ok    %s task(s): fields, steps, budgets, blocked_by and measurements all check\n' "$N"
  [ "${#NOTES[@]}" -eq 0 ] || printf '%s\n' "${NOTES[@]}"
  if [ "$N" -ne 1 ]; then
    printf 'approval  required  %s tasks: the human approves the split\n' "$N"
  elif [ "$QUALITY_DROPPED" = 1 ]; then
    printf 'approval  required  a quality step is dropped: the human approves it\n'
  elif [ "$VERIFY_DROPPED" = 1 ]; then
    printf 'approval  required  verify is dropped: the human approves it\n'
  elif [ "$MAXPAR" -gt 1 ]; then
    printf 'approval  required  max_parallel is %s: the human approves how many tasks may run at once\n' "$MAXPAR"
  else
    printf 'approval  silent  one task, every quality step kept\n'
  fi
  printf '\nVERDICT: PASS\n'
  exit 0
fi
for m in "${FAILS[@]}"; do printf 'FAIL  %s\n' "$m"; done
printf '\nVERDICT: FAIL (%s problem(s))\n' "${#FAILS[@]}"
exit 1
