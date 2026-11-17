#!/usr/bin/env bash
# Finds model tiers that have drifted apart. A drift detector in the agent-registry-guard.sh
# family, not a lookup at run time: an agent's tier is typed in several places, and nothing
# else notices when they disagree (ROADMAP.md Phase 34: an agent's table row said
# Sonnet while its dispatch said Haiku, and nobody saw it until registration forced the issue).
#
# Every agent's frontmatter `model` is the value. It is checked against:
#
#   table-row  each `| **Name** | **Tier** |` row in context/model-selection-strategy.md. The name must
#       resolve to an agent file, so a renamed agent cannot quietly drop out of the check.
#   dispatch-model  each dispatch site in commands/, context/ and agents/ that types a `model: "<tier>"`
#       literal within two lines of its `subagent_type: "sparkle:<name>"`. A literal further
#       away is not seen.
#   tdd-typed-model, tdd-start-row  the TDD agent's two checks. It takes the task's model and effort from Scout's graph, so a literal at
#       its dispatch sites would silently beat the map (tdd-typed-model), and with no graph entry it runs at
#       frontmatter, which must be the map's starting row (tdd-start-row). (The Batch Test agent was the
#       second agent here until it was folded into the TDD agent in v16.3.4.)
#   agent-effort  every agent's frontmatter names an `effort` (low, medium or high), so no agent runs at
#       whatever default the model happens to have, and the dispatch description's effort letter
#       (agent-registry-guard.sh dispatch-letters) has a value to match.
#   built-in-dispatch  every dispatch of a built-in agent type (Explore, general-purpose, ...) names a `model` and an
#       `effort` within six lines of its `subagent_type:`. Such a type has no frontmatter of ours, so
#       without them it inherits the session's model (an unset Explore dispatch ran on Opus).
#   command-model  no command carries `model:` in its frontmatter, and /sparkle:ignite and /sparkle:c4 carry
#       `effort:`. A command's model holds only for the turn it starts, and a background agent
#       reporting back starts the next one (https://code.claude.com/docs/en/skills, Frontmatter
#       reference; context/subagent-dispatch.md § A command's model), so the table is a
#       recommendation that hooks/session-notice.sh and the command itself say out loud.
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

# table-row
rows=0
while IFS=$'\t' read -r label tier; do
  [ -n "$label" ] || continue
  rows=$((rows + 1))
  agent=$(printf '%s' "$label" | tr 'A-Z ' 'a-z-')-agent
  tier=$(printf '%s' "$tier" | tr 'A-Z' 'a-z')
  if [ -z "${MODEL[$agent]:-}" ]; then
    report "table-row model-selection-strategy.md: row '$label' names no agent ($agent)"
  elif [ "${MODEL[$agent]}" != "$tier" ]; then
    report "table-row model-selection-strategy.md: row '$label' says $tier, $agent's frontmatter says ${MODEL[$agent]}"
  fi
done < <(tr -d '\r' < "$STRATEGY" | sed -nE 's/^\| \*\*([^*]+)\*\* \| \*\*(Haiku|Sonnet|Opus|Fable)\*\* \|.*$/\1\t\2/p')
# Zero rows means the table format changed. An empty check would pass everything.
[ "$rows" -gt 0 ] || { echo "model-tier-lint: found no tier rows in $STRATEGY -- its table format may have changed" >&2; exit 2; }

# dispatch-model, tdd-typed-model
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
      report "tdd-typed-model $rel: types model \"$tier\" for $agent, which would beat the task's model from Scout's graph" ;;
    *)
      # An unknown agent is agent-registry-guard.sh dispatch-resolves's finding, not this one's.
      if [ -n "${MODEL[$agent]:-}" ] && [ "${MODEL[$agent]}" != "$tier" ]; then
        report "dispatch-model $rel: dispatches $agent at $tier, its frontmatter says ${MODEL[$agent]}"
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

# tdd-start-row
start=$(tr -d '\r' < "$MAP" | sed -nE 's/^\| No signal fires \| `([a-z]+)` \| `([a-z]+)` \|.*$/\1\t\2/p' | head -n 1)
[ -n "$start" ] || { echo "model-tier-lint: found no 'No signal fires' row in $MAP -- its table format may have changed" >&2; exit 2; }
start_model=${start%%$'\t'*}
start_effort=${start#*$'\t'}
# shellcheck disable=SC2043  # a list of one: another agent is a one-word addition
for agent in build-tdd-agent; do
  if [ "${MODEL[$agent]:-}" != "$start_model" ] || [ "${EFFORT[$agent]:-}" != "$start_effort" ]; then
    report "tdd-start-row $agent's frontmatter is '${MODEL[$agent]:-}' at '${EFFORT[$agent]:-}', the map starts at $start_model at $start_effort"
  fi
done

# agent-effort
for f in "$ROOT"/agents/*.md; do
  [ -f "$f" ] || continue
  a=$(basename "$f" .md)
  case "${EFFORT[$a]:-}" in
    low|medium|high) ;;
    "") report "agent-effort agents/$a.md: no 'effort:' in frontmatter -- it would run at the model's default" ;;
    *) report "agent-effort agents/$a.md: effort '${EFFORT[$a]}' is not low, medium or high" ;;
  esac
done

# built-in-dispatch
while IFS=$'\t' read -r loc agent; do
  [ -n "$loc" ] || continue
  report "built-in-dispatch ${loc#"$ROOT"/}: dispatches built-in type $agent without both model and effort -- it would inherit the session's model"
done < <(for f in "${files[@]}"; do
    [ -f "$f" ] || continue
    tr -d '\r' < "$f" | awk -v f="$f" '
      function flush() { if (cur != "" && !(hasm && hase)) printf "%s:%d\t%s\n", f, at, cur; cur = "" }
      {
        if (match($0, /subagent_type:[[:space:]]*"?[A-Za-z][A-Za-z0-9_-]*/)) {
          s = substr($0, RSTART, RLENGTH); sub(/^subagent_type:[[:space:]]*"?/, "", s)
          flush()
          if (s != "sparkle") { cur = s; at = NR; left = 6; hasm = 0; hase = 0 }
        }
        if (cur != "") {
          if ($0 ~ /model:[[:space:]]*"?(haiku|sonnet|opus|fable)/) hasm = 1
          if ($0 ~ /effort:[[:space:]]*"?(low|medium|high)/) hase = 1
          if (left-- <= 0) flush()
        }
      }
      END { flush() }'
  done)

# command-model
for cmd in ignite c4; do
  cf="$ROOT/commands/$cmd.md"
  [ -f "$cf" ] || continue
  fm=$(tr -d '\r' < "$cf" | awk 'NR == 1 { if ($0 != "---") exit; next } $0 == "---" { exit } { print }')
  printf '%s\n' "$fm" | grep -q "^effort:[[:space:]]*[a-z]" \
    || report "command-model commands/$cmd.md: no 'effort:' in frontmatter -- its first turn would run at the user's effort"
done
for cf in "$ROOT"/commands/*.md; do
  [ -f "$cf" ] || continue
  cmd=$(basename "$cf" .md)
  have=$(tr -d '\r' < "$cf" | awk 'NR == 1 { if ($0 != "---") exit; next } $0 == "---" { exit } /^model:/ { print $2 }')
  [ -n "$have" ] || continue
  report "command-model commands/$cmd.md: model '$have' in frontmatter -- it holds one turn, then the session's model returns; recommend it in model-selection-strategy.md's command table instead"
done

if [ "$fail" -ne 0 ]; then
  echo "model-tier-lint: FAIL"
  exit 1
fi
echo "model-tier-lint: PASS ($rows table rows, $sites dispatch sites, 1 agent against the map)"
exit 0
