#!/usr/bin/env bash
# Finds model tiers that have drifted apart. A drift detector in the agent-registry-guard.sh
# family, not a lookup at run time: an agent's tier is typed in several places, and nothing
# else notices when they disagree (ROADMAP.md Phase 34: c4-entity-aggregator's table row said
# Sonnet while its dispatch said Haiku, and nobody saw it until registration forced the issue).
#
# Every agent's frontmatter `model` is the value. It is checked against:
#
#   L1  each `| **Name** | **Tier** |` row in context/model-selection-strategy.md. The name must
#       resolve to an agent file, so a renamed agent cannot quietly drop out of the check.
#   L2  each dispatch site in commands/, context/ and agents/ that types a `model: "<tier>"`
#       literal within two lines of its `subagent_type: "sparkle:<name>"`. A literal further
#       away is not seen.
#   L3  the TDD agent. It takes the task's model and effort from Scout's graph, so a literal at
#       its dispatch sites would silently beat the map (L3a), and with no graph entry it runs at
#       frontmatter, which must be the map's starting row (L3b). (The Batch Test agent was the
#       second agent here until it was folded into the TDD agent in v16.3.4.)
#
# It does not compare frontmatter with the map in general: the map sets per-task values, and
# only this agent reads them (context/model-map.md).
#
# Usage: model-tier-lint.sh [repo-root]     (defaults to the repo this script lives in)
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = PASS, 1 = FAIL (prints every disagreement), 2 = usage/error.

set -o pipefail

ROOT=""
while [ $# -gt 0 ]; do
  case "$1" in
    -*) echo "model-tier-lint: unknown flag '$1' -- this gate has no flags" >&2; exit 2 ;;
    *) [ -z "$ROOT" ] || { echo "model-tier-lint: usage: model-tier-lint.sh [repo-root]" >&2; exit 2; }
       ROOT="$1" ;;
  esac
  shift
done
if [ -z "$ROOT" ]; then
  ROOT=$(cd "$(dirname "$0")/.." 2>/dev/null && pwd) || { echo "model-tier-lint: cannot resolve repo root" >&2; exit 2; }
fi
STRATEGY="$ROOT/context/model-selection-strategy.md"
MAP="$ROOT/context/model-map.md"
for need in "$ROOT/agents" "$STRATEGY" "$MAP"; do
  [ -e "$need" ] || { echo "model-tier-lint: $need not found" >&2; exit 2; }
done

fail=0
report() { fail=1; printf '  - %s\n' "$1"; }

declare -A MODEL EFFORT
for f in "$ROOT"/agents/*.md; do
  [ -f "$f" ] || continue
  while IFS=$'\t' read -r key val; do
    case "$key" in
      name) name="$val" ;;
      model) MODEL["$name"]="$val" ;;
      effort) EFFORT["$name"]="$val" ;;
    esac
  done < <(tr -d '\r' < "$f" | awk -v base="$(basename "$f" .md)" '
    NR == 1 { if ($0 != "---") exit; print "name\t" base; next }
    $0 == "---" { exit }
    /^(model|effort):/ { k = $1; sub(/:$/, "", k); v = $2; gsub(/"/, "", v); print k "\t" v }')
done

# L1
rows=0
while IFS=$'\t' read -r label tier; do
  [ -n "$label" ] || continue
  rows=$((rows + 1))
  agent=$(printf '%s' "$label" | tr 'A-Z ' 'a-z-')-agent
  tier=$(printf '%s' "$tier" | tr 'A-Z' 'a-z')
  if [ -z "${MODEL[$agent]:-}" ]; then
    report "L1 model-selection-strategy.md: row '$label' names no agent ($agent)"
  elif [ "${MODEL[$agent]}" != "$tier" ]; then
    report "L1 model-selection-strategy.md: row '$label' says $tier, $agent's frontmatter says ${MODEL[$agent]}"
  fi
done < <(tr -d '\r' < "$STRATEGY" | sed -nE 's/^\| \*\*([^*]+)\*\* \| \*\*(Haiku|Sonnet|Opus|Fable)\*\* \|.*$/\1\t\2/p')
# Zero rows means the table format changed. An empty check would pass everything.
[ "$rows" -gt 0 ] || { echo "model-tier-lint: found no tier rows in $STRATEGY -- its table format may have changed" >&2; exit 2; }

# L2, L3a
sites=0
files=("$ROOT"/agents/*.md)
for dir in commands context; do
  [ -d "$ROOT/$dir" ] || continue
  while IFS= read -r f; do files+=("$f"); done < <(find "$ROOT/$dir" -type f -name '*.md')
done
while IFS=$'\t' read -r loc agent tier; do
  [ -n "$loc" ] || continue
  sites=$((sites + 1))
  rel="${loc#"$ROOT"/}"
  case "$agent" in
    build-tdd-agent)
      report "L3a $rel: types model \"$tier\" for $agent, which would beat the task's model from Scout's graph" ;;
    *)
      # An unknown agent is agent-registry-guard.sh A2's finding, not this one's.
      if [ -n "${MODEL[$agent]:-}" ] && [ "${MODEL[$agent]}" != "$tier" ]; then
        report "L2 $rel: dispatches $agent at $tier, its frontmatter says ${MODEL[$agent]}"
      fi ;;
  esac
done < <(for f in "${files[@]}"; do
    [ -f "$f" ] || continue
    tr -d '\r' < "$f" | awk -v f="$f" '
      {
        line = $0
        if (match(line, /subagent_type:[[:space:]]*"?sparkle:[a-z0-9-]+/)) {
          s = substr(line, RSTART, RLENGTH); sub(/.*sparkle:/, "", s)
          cur = s; left = 3
        }
        if (left > 0) {
          if (match(line, /model:[[:space:]]*"(haiku|sonnet|opus|fable)"/)) {
            m = substr(line, RSTART, RLENGTH); sub(/^model:[[:space:]]*"/, "", m); sub(/"$/, "", m)
            printf "%s:%d\t%s\t%s\n", f, NR, cur, m
            left = 0
          } else left--
        }
      }'
  done)

# L3b
start=$(tr -d '\r' < "$MAP" | sed -nE 's/^\| No signal fires \| `([a-z]+)` \| `([a-z]+)` \|.*$/\1\t\2/p' | head -n 1)
[ -n "$start" ] || { echo "model-tier-lint: found no 'No signal fires' row in $MAP -- its table format may have changed" >&2; exit 2; }
start_model=${start%%$'\t'*}
start_effort=${start#*$'\t'}
# shellcheck disable=SC2043  # a list of one: another agent is a one-word addition
for agent in build-tdd-agent; do
  if [ "${MODEL[$agent]:-}" != "$start_model" ] || [ "${EFFORT[$agent]:-}" != "$start_effort" ]; then
    report "L3b $agent's frontmatter is '${MODEL[$agent]:-}' at '${EFFORT[$agent]:-}', the map starts at $start_model at $start_effort"
  fi
done

if [ "$fail" -ne 0 ]; then
  echo "model-tier-lint: FAIL"
  exit 1
fi
echo "model-tier-lint: PASS ($rows table rows, $sites dispatch sites, 1 agent against the map)"
exit 0
