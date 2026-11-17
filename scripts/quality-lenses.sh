#!/usr/bin/env bash
# Which quality lenses the standards agent is given for this project (ROADMAP.md Phase 87, Wave 2
# item 6; docs/quality-programme-design.md § The standards agent's lenses and § The lenses are pasted). The stopgap loader, until Phase 56.
#
# A lens is one dimension's checklist, cut out of agents/build-standards-agent.md into
# context/lenses/<dimension>.md and named as a checker of that dimension in
# context/quality-registry.yaml. This script decides which of them apply, so the agent no
# longer decides what to check. With --inject it also prints each `load` lens's text, which the
# session pastes into the standards dispatch (docs/quality-programme-design.md § The lenses are pasted): the agent is handed its lenses instead of
# being told to read them, and hooks/dispatch-record.sh re-hashes what was pasted.
#
# A lens loads when its dimension's effective mode is enforce or advise (the defaults merged
# with the project's .sparkle/quality.md, read through `scripts/quality-topology-check.sh
# --effective`). A lens for an off or n/a dimension is listed as skipped, with the mode.
#
# A dimension that applies only to some surfaces (applies_when other than `always`) loads when
# a fact script says the change has one of them: scripts/api-surface.sh for `api`,
# scripts/llm-surface.sh for `llm` (Wave 2 item 6b), the `service_surface` check below for
# `service`, each given the task file and the changed files, and its first line is the reason. When every surface's script says no, the lens is
# skipped. A surface with no fact script yet (ui, data-store, ...), or a script that could not
# answer (exit 2), follows docs/quality-programme-design.md § When applies_when misfires: a security dimension (family protects-people-and-data)
# fails closed and loads, every other one fails open and is skipped. Either way the line says so.
#
# A lens that checks only part of its dimension has a condition of its own (docs/quality-programme-design.md § Lenses decide their own n/a), decided here
# by a fact, never by the agent: functional-completeness needs a journey design for the task (a
# <slug>-*-user-journey.md in the design folder beside the task file's folder, so
# .sparkle/design/ for .sparkle/tasks/<slug>.md, and not owned by a longer task slug: see
# context/slug-rules.md § Journey and design files), and documentation-accuracy needs
# scripts/api-surface.sh to say yes. A lens that would load is skipped when its condition says
# no, with the fact as the reason. A condition that cannot be answered (no --task to take the
# slug from) follows docs/quality-programme-design.md § When applies_when misfires, as a surface does. scripts/commit-guard.sh's `lenses-delivered` check and
# scripts/quality-evidence.sh run this script, so a lens it skips is owed by neither, and its
# evidence line reads `skipped — <the reason here>`.
#
# Usage:
#   quality-lenses.sh [--inject] [--quality <quality.md>] [--task <task-file>] [<changed-file>...]
#       --quality is the project's quality.md; left out, the topology check's own default,
#       .sparkle/quality.md in the current directory, or the registry's defaults when there
#       is none. A named file that is missing exits 2. --task and the changed files go to the
#       surface scripts; with neither, no surface can be checked, and docs/quality-programme-design.md § When applies_when misfires decides.
#
# Output, one line per lens, in registry order, TAB-separated:
#   load <TAB> <lens path> <TAB> <dimension> <TAB> <mode> <TAB> <why>
#   skip <TAB> <lens path> <TAB> <dimension> <TAB> <mode> <TAB> <why>
# An advise lens's findings report and never block (docs/quality-programme-design.md § Does advise ever block); the agent reads the mode here.
#
# --inject: after those lines, one block per `load` lens (each lens file once), in the same order:
#   === LENS <id> sha256:<hash> ===  /  the lens text  /  === END LENS <id> ===
# The format and the hash are scripts/lib/lens-block.sh's. scripts/commit-guard.sh's `lenses-delivered` check refuses a
# phase commit whose last standards dispatch did not carry every `load` lens at its file's hash.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = listed, 1 = the project's quality.md fails its check (nothing listed), 2 = usage/error.

set -uo pipefail

die() { printf 'quality-lenses: %s\n' "$1" >&2; exit 2; }

# The associative arrays below need bash 4. macOS ships bash 3.2, where `declare -A` failed and
# this script printed nothing and exited 0, so scripts/commit-guard.sh's `lenses-delivered` check owed no lens and passed
# a standards dispatch that carried none. Refuse first, so every caller fails closed.
[ "${BASH_VERSINFO[0]:-0}" -ge 4 ] || die "needs bash 4 or later, and this is bash ${BASH_VERSION:-unknown} -- macOS ships 3.2: install a newer bash (e.g. brew install bash) and put it first on PATH"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$SCRIPT_DIR/.."
TOPO="$SCRIPT_DIR/quality-topology-check.sh"
REGISTRY="$ROOT/context/quality-registry.yaml"
PARSE_AWK="$SCRIPT_DIR/lib/quality-registry-parse.awk"
LENS_DIR="context/lenses/"
# shellcheck source=lib/lens-block.sh
. "$SCRIPT_DIR/lib/lens-block.sh"

INJECT=0
QUALITY=""
TASK=""
FILES=()
while [ $# -gt 0 ]; do
  case "$1" in
    --quality)
      [ $# -ge 2 ] && [ -n "$2" ] || die "--quality takes the path to a quality.md"
      QUALITY="$2"; shift 2 ;;
    --task)
      [ $# -ge 2 ] && [ -n "$2" ] || die "--task takes the path to the task file"
      TASK="$2"; shift 2 ;;
    --inject) INJECT=1; shift ;;
    --) shift; FILES+=("$@"); break ;;
    -*) die "unknown argument '$1' — this loader takes --inject, --quality <file>, --task <file> and changed files, and has no override flags" ;;
    *) FILES+=("$1"); shift ;;
  esac
done
[ -f "$REGISTRY" ] || die "registry not found: $REGISTRY"

eff=$(bash "$TOPO" --effective ${QUALITY:+"$QUALITY"} 2>&1); rc=$?
if [ "$rc" -ne 0 ]; then
  printf '%s\n' "$eff" >&2
  [ "$rc" -eq 1 ] && { printf 'quality-lenses: FAIL — the project'"'"'s quality.md fails scripts/quality-topology-check.sh; fix it first\n' >&2; exit 1; }
  die "scripts/quality-topology-check.sh could not run (exit $rc)"
fi

# applies_when and family per dimension, straight from the registry (the topology does not
# change either).
declare -A APPLIES FAMILY
while IFS=$'\t' read -r id applies family; do
  APPLIES[$id]="$applies"; FAMILY[$id]="$family"
done < <(awk -f "$PARSE_AWK" "$REGISTRY" | awk -F'\t' '
  $1 == "F" { v[$2, $4] = $5; if ($2 > n) n = $2 }
  END { for (i = 1; i <= n; i++) print v[i, "id"] "\t" v[i, "applies_when"] "\t" v[i, "family"] }')

# service_surface -- sets SURF_RC and SURF_LINE: does the change touch a request handler, a
# background job or a call to another service? A fact about the changed files, never the agent's
# judgment. Three signals, any one is enough: scripts/api-surface.sh says yes (an API is served
# by a service); a changed code file registers a route or handler; a changed code file starts a
# background job or calls another service over HTTP. Documentation files are skipped. With no
# changed code file to read and no API signal, the surface is uncertain (exit 2 in effect), and
# docs/quality-programme-design.md § When applies_when misfires decides. The patterns are a starting list a test exercises, not a complete one.
SERVICE_PATTERNS='@(app|router|bp|blueprint)\.(get|post|put|patch|delete|route)\(|\b(app|router)\.(get|post|put|patch|delete|use)\(|\[Http(Get|Post|Put|Patch|Delete)|\.Map(Get|Post|Put|Patch|Delete)\(|createServer\(|http\.server|HTTPServer|FastAPI\(|Flask\(|express\(|@(Get|Post|Controller)\(|BackgroundService|IHostedService|celery|apscheduler|node-cron|bullmq|setInterval\(|requests\.(get|post|put|patch|delete)\(|httpx\.|urllib\.request|http\.client|aiohttp|\bfetch\(|axios|HttpClient|grpc'
service_surface() {
  local f n=0 hit="" out rc
  out=$(bash "$SCRIPT_DIR/api-surface.sh" ${TASK:+--task "$TASK"} "${FILES[@]}" 2>&1 < /dev/null); rc=$?
  if [ "$rc" = 0 ]; then
    SURF_RC=0; SURF_LINE="service-surface: yes — an API is served ($(printf '%s\n' "$out" | head -n 1 | tr -d '\r'))"; return
  fi
  for f in "${FILES[@]}"; do
    case "$f" in *.md|*.MD|*.markdown|*.rst|*.txt|*.adoc) continue ;; esac
    [ -f "$f" ] || continue
    n=$((n + 1))
    if grep -q -E -e "$SERVICE_PATTERNS" "$f" 2> /dev/null; then hit="$f"; break; fi
  done
  if [ -n "$hit" ]; then
    SURF_RC=0; SURF_LINE="service-surface: yes — $hit registers a request handler, starts a background job or calls another service"
  elif [ "$n" -gt 0 ]; then
    SURF_RC=1; SURF_LINE="service-surface: no — $n changed code file(s) checked; no request handler, background job or call to another service"
  else
    SURF_RC=2; SURF_LINE="service-surface: no changed code file to read"
  fi
}

# surface <name> -- sets SURF_RC (0 yes, 1 no, 2 could not answer, 3 no fact script) and
# SURF_LINE (the script's first line). Each script runs once per loader run.
declare -A SURF_RC_OF SURF_LINE_OF
surface() {
  local s="$1" script out
  case "$s" in
    api) script=api-surface.sh ;;
    llm) script=llm-surface.sh ;;
    service) script=service ;;
    *) SURF_RC=3; SURF_LINE=""; return ;;
  esac
  if [ -z "${SURF_RC_OF[$s]+x}" ]; then
    if [ "$script" = service ]; then
      service_surface; SURF_RC_OF[$s]=$SURF_RC; SURF_LINE_OF[$s]=$SURF_LINE
    else
      out=$(bash "$SCRIPT_DIR/$script" ${TASK:+--task "$TASK"} "${FILES[@]}" 2>&1 < /dev/null)
      SURF_RC_OF[$s]=$?
      SURF_LINE_OF[$s]=$(printf '%s\n' "$out" | head -n 1 | tr -d '\r')
    fi
  fi
  SURF_RC="${SURF_RC_OF[$s]}"; SURF_LINE="${SURF_LINE_OF[$s]}"
  case "$SURF_RC" in 0|1) ;; *) SURF_RC=2 ;; esac
}

# lens_condition <lens path> -- the condition a lens adds to its dimension's (docs/quality-programme-design.md § Lenses decide their own n/a), or nothing.
lens_condition() {
  case "$1" in
    context/lenses/functional-completeness.md) echo journey ;;
    context/lenses/documentation-accuracy.md) echo api ;;
  esac
}

# journey_owned_by_longer <design file name> -- 0 when a longer task slug that extends $slug also
# prefixes the name. A journey design belongs to the LONGEST task slug that prefixes its name
# (context/slug-rules.md § Journey and design files): auth-api-checkout-user-journey.md is task
# auth-api's, not task auth's, when .sparkle/tasks/auth-api.md exists (BUG-154).
journey_owned_by_longer() {
  local t other
  for t in "$(dirname "$TASK")/$slug"-*.md; do
    [ -f "$t" ] || continue
    other="${t##*/}"; other="${other%.md}"
    case "$1" in "$other"-*-user-journey.md) return 0 ;; esac
  done
  return 1
}

# condition <name> -- sets SURF_RC and SURF_LINE, as surface does. `journey` is a file lookup:
# the task's journey design, in the design folder beside the task file's folder.
condition() {
  local slug f
  [ "$1" = journey ] || { surface "$1"; return; }
  if [ -z "$TASK" ]; then
    SURF_RC=2; SURF_LINE="no --task given, so no slug to look a journey design up by"; return
  fi
  slug="${TASK##*/}"; slug="${slug%.md}"
  for f in "$(dirname "$TASK")/../design/$slug"-*-user-journey.md; do
    journey_owned_by_longer "${f##*/}" && continue
    if [ -f "$f" ]; then SURF_RC=0; SURF_LINE="journey design found: .sparkle/design/${f##*/}"; return; fi
  done
  SURF_RC=1; SURF_LINE="no journey design: no .sparkle/design/$slug-*-user-journey.md"
}

LISTED=$(while IFS=$'\t' read -r id mode _ _ chk _; do
  [ -n "$id" ] || continue
  for path in ${chk//,/ }; do
    [[ "$path" == "$LENS_DIR"* ]] || continue
    case "$mode" in
      enforce|advise) ;;
      *) printf 'skip\t%s\t%s\t%s\t%s\n' "$path" "$id" "${mode%% *}" "the topology sets it ${mode}"; continue ;;
    esac
    applies="${APPLIES[$id]//[[:space:]\[\]]/}"
    if [ "$applies" = always ]; then
      kind=load why="applies always"
    else
      yes="" no="" open=""
      for s in ${applies//,/ }; do
        surface "$s"
        case "$SURF_RC" in
          0) yes="$s: $SURF_LINE"; break ;;
          1) no="${no:+$no; }$s: $SURF_LINE" ;;
          2) open="${open:+$open, }$s (its check could not answer: $SURF_LINE)" ;;
          3) open="${open:+$open, }$s (no surface check yet)" ;;
        esac
      done
      if [ -n "$yes" ]; then kind=load why="$yes"
      elif [ -z "$open" ]; then kind=skip why="$no"
      elif [ "${FAMILY[$id]}" = protects-people-and-data ]; then
        kind=load why="applies to ${applies}; surface uncertain for ${open}, and a security dimension fails closed"
      else
        kind=skip why="applies to ${applies}; surface uncertain for ${open}, and a non-security dimension fails open"
      fi
    fi
    # The lens's own condition, once its dimension applies (docs/quality-programme-design.md § Lenses decide their own n/a).
    cond=$(lens_condition "$path")
    if [ "$kind" = load ] && [ -n "$cond" ]; then
      condition "$cond"
      case "$SURF_RC" in
        0) why="$cond: $SURF_LINE" ;;
        1) kind=skip why="$cond: $SURF_LINE" ;;
        *)
          if [ "${FAMILY[$id]}" = protects-people-and-data ]; then
            why="the lens needs $cond, uncertain ($SURF_LINE), and a security dimension fails closed"
          else
            kind=skip why="the lens needs $cond, uncertain ($SURF_LINE), and a non-security dimension fails open"
          fi ;;
      esac
    fi
    printf '%s\t%s\t%s\t%s\t%s\n' "$kind" "$path" "$id" "$mode" "$why"
  done
done <<< "$eff")
[ -z "$LISTED" ] || printf '%s\n' "$LISTED"
[ "$INJECT" = 1 ] || exit 0

# The blocks. Each lens file once, though two dimensions could name the same one.
declare -A SEEN
while IFS=$'\t' read -r kind path _; do
  [ "$kind" = load ] && [ -z "${SEEN[$path]+x}" ] || continue
  SEEN[$path]=1
  [ -f "$ROOT/$path" ] || die "lens file not found: $path"
  lid="${path##*/}"; lid="${lid%.md}"
  printf '\n'
  lens_print_block "$lid" "$ROOT/$path"
done <<< "$LISTED"
exit 0
