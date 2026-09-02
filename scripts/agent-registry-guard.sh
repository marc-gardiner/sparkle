#!/usr/bin/env bash
# Deterministic registry check for agents/*.md and their dispatch sites.
#
# Two failures this catches, both of which are silent at runtime rather than loud:
#
#   A1  An agent file's frontmatter is incomplete or its `name` does not match its
#       filename. A `name` mismatch means `subagent_type: "sparkle:<file>"` resolves to
#       nothing; a missing `tools:` means the agent dispatches with the FULL tool surface
#       (Claude Code inherits every available tool when the field is absent —
#       https://code.claude.com/docs/en/sub-agents.md), which is the gap ROADMAP Phase 3
#       closed and the one most likely to reopen by copy-paste.
#   A2  A command dispatches `sparkle:<name>` with no agent file declaring that name, or
#       tells an agent to read a methodology file that is already its own system prompt
#       (the extra read turn per dispatch Phase 3 removed).
#
# This was written ad hoc during the agent rename and caught nothing that time. It is kept
# as a script precisely because nothing else checks the pairing — the failure mode is an
# agent that silently dispatches as something else, which no test of the agent's own
# behaviour can see.
#
# Usage: agent-registry-guard.sh [repo-root]   (default: the repo this script lives in)
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = PASS, 1 = FAIL (prints every offending file), 2 = usage/error.

set -o pipefail

ROOT="${1:-}"
if [ -z "$ROOT" ]; then
  ROOT=$(cd "$(dirname "$0")/.." 2>/dev/null && pwd) || { echo "agent-registry-guard: cannot resolve repo root" >&2; exit 2; }
fi
[ -d "$ROOT/agents" ] || { echo "agent-registry-guard: no agents/ directory under $ROOT" >&2; exit 2; }

fail=0
report() { fail=1; printf '  - %s\n' "$1"; }

# --- A1: every agent file is a complete, self-consistent registration -------------
names=""
for f in "$ROOT"/agents/*.md; do
  [ -e "$f" ] || { echo "agent-registry-guard: no agent files under $ROOT/agents" >&2; exit 2; }
  base=$(basename "$f" .md)

  if [ "$(head -n 1 "$f")" != "---" ]; then
    report "A1 $base: no YAML frontmatter — dispatches as general-purpose, not as sparkle:$base"
    continue
  fi
  # The frontmatter is everything up to the second '---' line.
  fm=$(awk 'NR==1{next} /^---$/{exit} {print}' "$f")

  declared=$(printf '%s\n' "$fm" | sed -n 's/^name:[[:space:]]*//p' | head -n 1)
  [ "$declared" = "$base" ] || report "A1 $base: frontmatter name is '$declared' — sparkle:$base would resolve to nothing"

  for key in description model tools; do
    printf '%s\n' "$fm" | grep -q "^${key}:[[:space:]]*[^[:space:]]" \
      || report "A1 $base: no '$key:' in frontmatter"
  done
  names="$names $base"
done

# --- A2: every dispatch resolves, and no command re-reads a system prompt ----------
# Agents dispatch agents too (build-documentation-agent dispatches c4-verifier), and that
# site was missed by every prose pass precisely because it does not live in commands/.
for f in "$ROOT"/commands/*.md "$ROOT"/agents/*.md; do
  [ -e "$f" ] || continue
  cmd=$(basename "$f")

  # sparkle:<name> dispatches must name a real agent.
  # All three spellings are valid yaml and all three dispatch: double-quoted,
  # single-quoted, and bare. Only the first was scanned, so a typo'd agent name
  # in either other form resolved to nothing and the guard reported PASS —
  # exactly the silent failure it exists to catch (BUG-19, ROADMAP.md Phase 54).
  #
  # Each alternative is CLOSED — a quote, or end of line for the bare form.
  # Without that anchor the pattern matches a prefix, and the documentation
  # placeholder `subagent_type: "sparkle:design-<phase>-agent"` reports as a
  # dispatch of the non-existent agent `design-`. It must fail the whole match,
  # as it did before.
  #
  # This widening changes no existing site: all 18 dispatches in the repo today
  # are double-quoted. It stays a hard failure, same as before.
  for ref in $(grep -oE "subagent_type:[[:space:]]*(\"sparkle:[a-z0-9-]+\"|'sparkle:[a-z0-9-]+'|sparkle:[a-z0-9-]+[[:space:]]*\$)" "$f" \
                 | sed "s/.*sparkle://; s/[\"']//g; s/[[:space:]]*\$//" | sort -u); do
    case " $names " in
      *" $ref "*) ;;
      *) report "A2 $cmd: dispatches sparkle:$ref, but agents/$ref.md declares no such name" ;;
    esac
  done

  # A prompt that tells a registered agent to read its own methodology file is the
  # per-dispatch read turn Phase 3 removed. Matching the path is enough: there is no
  # legitimate reason for a dispatch prompt to point at agents/ at all.
  while IFS= read -r line; do
    case "$line" in
      *"do NOT read"*|*"Do NOT read"*|*"never a pointer"*) continue ;;  # the notes telling agents not to
    esac
    report "A2 $cmd: dispatch prompt points at an agent file (the methodology is already that agent's system prompt): ${line#*:}"
  done < <(grep -nE 'read (from )?`\$\{CLAUDE_PLUGIN_ROOT\}/agents/' "$f")
done

if [ "$fail" -eq 1 ]; then
  echo "VERDICT: FAIL"
  exit 1
fi
echo "agent-registry-guard: $(printf '%s' "$names" | wc -w) agents registered, all dispatches resolve"
echo "VERDICT: PASS"
exit 0
