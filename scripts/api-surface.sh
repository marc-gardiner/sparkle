#!/usr/bin/env bash
# Does this phase touch an API surface? If so, scripts/quality-lenses.sh loads the api-security
# lens (context/lenses/api-security.md, the OWASP API Security Top 10 checklist).
#
# Usage: api-surface.sh [--task <task-file>] [--root <dir>] [<changed-file>...]
#
#   Exit 0  yes: prints "api-surface: yes — ..." and one line per signal
#   Exit 1  no:  prints one "api-surface: no — ..." line saying what was checked
#   Exit 2  usage error. The caller loads the lens anyway (fail closed, below)
#
# The answer is a fact about the task file and the changed files' names, never the agent's
# judgment (ROADMAP.md Phase 87, Wave 2 item 6b; docs/quality-programme-design.md § The standards agent's lenses). Three
# kinds of signal, any one is enough:
#
#   flag       the task file says `REST API: Yes` or `GraphQL API: Yes` (context/stages/spec.md
#              § API analysis), above its `## Trust Ledger` (or `## Guard & Recovery
#              Log`): below that is the record of earlier runs
#   schema     a changed file is an interface schema: openapi*, swagger* or asyncapi* (.yaml,
#              .yml, .json), .proto, .graphql, .graphqls or .gql. Matched by name, so a deleted
#              schema counts too. A changed .json, .yaml or .yml file that still exists and whose
#              first 4 KB carry the OpenAPI root field counts whatever its name (api.yaml,
#              MyApi.json): scripts/lib/api-spec.sh finds documents the same way. The file is
#              looked for under --root (default: the current directory)
#   uncertain  the task file named by --task could not be read. API security is a security
#              dimension, and those fail closed: when the surface is uncertain, the check runs
#              (docs/quality-programme-design.md § When applies_when misfires)
#
# Both patterns live in scripts/lib/api-patterns.sh, which scripts/adversarial-techniques.sh's
# contract trigger reads too. Known miss: a change to a route handler, with no schema change and
# no flag, says no; the answer prints what it checked, so a miss shows in the review.
#
# No override flag, per scripts/commit-guard.sh.

set -o pipefail

usage() { echo "api-surface: usage: api-surface.sh [--task <task-file>] [--root <dir>] [<changed-file>...]" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/api-patterns.sh
. "$SCRIPT_DIR/lib/api-patterns.sh"
# shellcheck source=lib/api-spec.sh
. "$SCRIPT_DIR/lib/api-spec.sh"

TASK=""
ROOT="."
FILES=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    --task) [ "$#" -ge 2 ] && [ -n "$2" ] || usage; TASK="$2"; shift 2 ;;
    --root) [ "$#" -ge 2 ] && [ -n "$2" ] || usage; ROOT="$2"; shift 2 ;;
    --) shift; FILES+=("$@"); break ;;
    -*) usage ;;
    *) FILES+=("$1"); shift ;;
  esac
done
[ -n "$TASK" ] || [ "${#FILES[@]}" -gt 0 ] || usage

hits=()

for f in "${FILES[@]}"; do
  b=$(printf '%s' "${f##*/}" | tr '[:upper:]' '[:lower:]')
  if printf '%s\n' "$b" | awk -v re="$API_SCHEMA_ERE" '$0 ~ re { found = 1 } END { exit !found }'; then
    hits+=("  $f  schema  an interface schema")
  elif api_spec_candidate "$f" && [ -f "$ROOT/$f" ] && api_spec_is_doc "$ROOT/$f"; then
    # BUG-480: an OpenAPI document is known by its root field, not its name.
    hits+=("  $f  schema  an OpenAPI document (root field)")
  fi
done

task_note=""
if [ -n "$TASK" ]; then
  if [ ! -f "$TASK" ] || [ ! -r "$TASK" ]; then
    # Fail closed: an unread task file may declare the surface the names cannot show.
    hits+=("  $TASK  uncertain  task file not found or unreadable, so the declared surface is unknown")
  else
    while IFS= read -r line; do
      hits+=("  $TASK:${line%%:*}  flag  ${line#*:}")
    done < <(awk -v re="$API_FLAG_ERE" '
      BEGIN { B = "(^|[^a-z0-9_])"; E = "([^a-z0-9_]|$)" }
      { line = $0; sub(/\r$/, "", line); low = tolower(line) }
      low ~ /^## (trust ledger|guard & recovery log)/ { exit }
      low ~ (B re E) { gsub(/^[ \t]+|[ \t]+$/, "", line); print NR ":" substr(line, 1, 120) }' "$TASK")
    [ "${#hits[@]}" -gt 0 ] || task_note="; the task file flags no REST or GraphQL API"
  fi
else
  task_note="; no task file given"
fi

if [ "${#hits[@]}" -gt 0 ]; then
  echo "api-surface: yes — ${#hits[@]} signal(s); ${#FILES[@]} changed file(s) checked"
  printf '%s\n' "${hits[@]}"
  exit 0
fi
echo "api-surface: no — ${#FILES[@]} changed file(s) checked; none is an interface schema$task_note"
exit 1
