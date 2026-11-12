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
#   A3  An agent file sits in a subfolder of agents/, at any depth. A1 and A2 read
#       agents/*.md only, so such a file is never checked, and Claude Code makes the
#       subfolder part of the agent's name ("Subfolders are part of the agent name" —
#       https://code.claude.com/docs/en/plugins-reference#standard-layout), so
#       `sparkle:<file>` would not reach it either. A loud failure, not recursion
#       (CHANGELOG.md 17.0.3): no subfolder layout
#       is planned, and recursing would guess at how such a name should be spelled.
#       Only .md files count: Claude Code reads agents from Markdown files, so a
#       non-.md file in a subfolder (an image, a JSON fixture) registers nothing.
#   A4  A dispatch site's `description:` does not start with the two letters of what the
#       dispatch runs at, then " · " (middle dot): model O opus, S sonnet, H haiku, then
#       effort L low, M medium, H high, as in "SM · Integration verify <slug> phase 1". The
#       letters are read from the dispatch's own `model:` / `effort:` lines, else the agent's
#       frontmatter; the TDD agent's value is the task's, known only at run time, so its
#       description starts with the placeholder `<me>`. A dispatch of a built-in type
#       (Explore, ...) has no frontmatter of ours and takes both from its own lines (the
#       lint, model-tier-lint.sh L5, fails one that names neither). The letters let the person
#       watching a run see, in the dispatch line, what each subagent costs.
#   A5  A dispatch site does not pin `run_in_background: false` (context/subagent-dispatch.md
#       rule 1). A site is the window A4 reads: a `subagent_type:` line and the lines under it up
#       to a blank line, a code fence, the next `subagent_type:` or six lines; a table row or a
#       one-line `Dispatch:` carries the pin on its own line. A placeholder type
#       (`sparkle:design-<phase>-agent`, `sparkle:<agent-name>`) and a mention with no colon
#       after the word are not sites. Left out, Claude Code may run the agent in the background;
#       its hand-back then starts a new turn, and a command's `model:` frontmatter, which holds
#       only for the turn it started in, no longer does: a Sonnet session fell back to Opus and
#       cost twice as much.
#
# This was written ad hoc during the agent rename and caught nothing that time. It is kept
# as a script precisely because nothing else checks the pairing — the failure mode is an
# agent that silently dispatches as something else, which no test of the agent's own
# behaviour can see.
#
# Usage: agent-registry-guard.sh [--map] [repo-root]
#          (repo-root defaults to the repo this script lives in)
#
#   --map  emits the CAPABILITY MAP instead of the pass line: every agent keyed on
#          what KIND of work it does, with the owning command as a column rather
#          than the organising principle. A command -> agent map would redraw the
#          tree that already exists; this one is built to make duplication visible.
#          Shapes are declared in context/capability-shapes.md — the single
#          judgment in the map. Everything else here is derived from the live
#          roster, so the table cannot drift from it the way a hand-maintained
#          one does (M1..M3 below fail closed when it tries).
#
# There is deliberately NO override flag, per scripts/commit-guard.sh. --map is a
# different OUTPUT, not a way to skip a check: A1 and A2 still run first, and a
# registry that fails them prints no map.
# Exit 0 = PASS, 1 = FAIL (prints every offending file), 2 = usage/error.

set -o pipefail

MODE=run
ROOT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --map) MODE=map ;;
    -*) echo "agent-registry-guard: unknown flag '$1' — the only flag is --map, and this gate has no override flags" >&2; exit 2 ;;
    *)
      [ -z "$ROOT" ] || { echo "agent-registry-guard: too many arguments — usage: agent-registry-guard.sh [--map] [repo-root]" >&2; exit 2; }
      ROOT="$1"
      ;;
  esac
  shift
done

if [ -z "$ROOT" ]; then
  ROOT=$(cd "$(dirname "$0")/.." 2>/dev/null && pwd) || { echo "agent-registry-guard: cannot resolve repo root" >&2; exit 2; }
fi
[ -d "$ROOT/agents" ] || { echo "agent-registry-guard: no agents/ directory under $ROOT" >&2; exit 2; }

DOT=$'\xc2\xb7'
fail=0
report() { fail=1; printf '  - %s\n' "$1"; }

# --map reads these back out. They are populated by the A1 loop rather than by a
# second pass over agents/ precisely so the map is built from the SAME resolution
# the gate runs on: a map derived independently is a second source of truth, which
# is the drift this whole mode exists to avoid.
declare -A AGENT_MODEL AGENT_EFFORT AGENT_TOOLS AGENT_CMD

# key_list <frontmatter> <key> — every value of a (possibly block-style) YAML
# key, one per line. Mirrors scripts/rules-index.sh's fm_list: standard
# YAML block-sequence style (`tools:` alone, `- Read` / `- Write` indented
# below) has nothing after the colon on the key's own line, so a check that
# only recognized the inline form (`grep -q "^${key}:[[:space:]]*[^[:space:]]"`)
# reported a complete, valid agent file as missing the key (bug hunt
# 2026-09-26, BUG-36). Used both to decide whether a required key has a
# value at all and to build the tools grant --map reads, so a block-style
# key is treated identically by both.
key_list() {
  printf '%s\n' "$1" | awk -v k="$2" '
    $0 ~ "^" k ":" {
      rest = substr($0, length(k) + 2)
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", rest)
      if (rest != "") { print rest; next }
      inblock = 1; next
    }
    inblock && /^[[:space:]]*-[[:space:]]*[^[:space:]]/ { sub(/^[[:space:]]*-[[:space:]]*/, ""); print; next }
    inblock { inblock = 0 }
  '
}

# --- A3: no agent file hides in a subfolder of agents/ ----------------------------
# Runs before A1 so that a tree whose agents were ALL moved into subfolders is a
# FAIL naming each file, not the "no agent files" usage error below.
while IFS= read -r p; do
  [ -n "$p" ] || continue
  report "A3 ${p#"$ROOT"/}: agent file in a subfolder of agents/ — this guard checks agents/*.md only, and the subfolder changes the agent's name; move it up to agents/"
done < <(find "$ROOT/agents" -mindepth 2 -type f -name '*.md' | sort)

# --- A1: every agent file is a complete, self-consistent registration -------------
names=""
for f in "$ROOT"/agents/*.md; do
  if [ ! -e "$f" ]; then
    [ "$fail" -eq 1 ] && { echo "VERDICT: FAIL"; exit 1; }
    echo "agent-registry-guard: no agent files under $ROOT/agents" >&2; exit 2
  fi
  base=$(basename "$f" .md)

  # Read once and strip CR up front, same as scripts/adversarial-guard.sh and
  # scripts/rules-safety-guard.sh: `head -n 1` does not strip a trailing CR,
  # so a CRLF-terminated file's first line reads as "---\r" and never equals
  # the literal three-dash string — a Windows-authored agent file with
  # entirely valid frontmatter was reported as having none at all (bug hunt
  # 2026-09-26, BUG-37, same defect and same fix as scripts/rules-index.sh).
  # Stripping CR from the whole file before any line-anchored match also
  # keeps the closing `---` delimiter (and every extracted field) correct,
  # not just the opening one.
  content=$(tr -d '\r' < "$f")

  if [ "$(printf '%s\n' "$content" | head -n 1)" != "---" ]; then
    report "A1 $base: no YAML frontmatter — dispatches as general-purpose, not as sparkle:$base"
    continue
  fi
  # The frontmatter is everything up to the second '---' line.
  fm=$(printf '%s\n' "$content" | awk 'NR==1{next} /^---$/{exit} {print}')

  # Unquoted and right-trimmed: `name: "foo-agent"` and `name: 'foo-agent'` are
  # the same YAML scalar as `name: foo-agent`, and trailing whitespace is not
  # part of it either. Comparing the raw text reported a correctly-registered
  # agent as resolving to nothing — a hard A1 failure on legal frontmatter,
  # with no override (bug hunt 2026-09-27, BUG-77).
  declared=$(printf '%s\n' "$fm" | sed -n 's/^name:[[:space:]]*//p' | head -n 1 \
    | sed -E 's/[[:space:]]+$//; s/^"(.*)"$/\1/; s/^'"'"'(.*)'"'"'$/\1/')
  [ "$declared" = "$base" ] || report "A1 $base: frontmatter name is '$declared' — sparkle:$base would resolve to nothing"

  for key in description model tools; do
    [ -n "$(key_list "$fm" "$key")" ] \
      || report "A1 $base: no '$key:' in frontmatter"
  done
  names="$names $base"

  # Stashed for --map. The owning command is read out of the agent's own
  # description ("for the /sparkle:build workflow"), not out of a second table:
  # every agent already states it, so it is derived, not declared twice.
  AGENT_MODEL[$base]=$(printf '%s\n' "$fm" | sed -n 's/^model:[[:space:]]*//p' | head -n 1 \
    | sed -E 's/[[:space:]]+$//; s/^"(.*)"$/\1/; s/^'"'"'(.*)'"'"'$/\1/')
  AGENT_EFFORT[$base]=$(printf '%s\n' "$fm" | sed -n 's/^effort:[[:space:]]*//p' | head -n 1 \
    | sed -E 's/[[:space:]]+$//; s/^"(.*)"$/\1/; s/^'"'"'(.*)'"'"'$/\1/')
  AGENT_TOOLS[$base]=$(key_list "$fm" tools | paste -sd, -)
  AGENT_CMD[$base]=$(printf '%s\n' "$fm" | sed -n 's/^description:[[:space:]]*//p' | head -n 1 \
    | grep -oE '/sparkle:[a-z0-9-]+' | sort -u | tr '\n' ',' | sed 's/,$//')
done

# --- A2: every dispatch resolves, and no command re-reads a system prompt ----------
# Dispatch sites live outside commands/ too. An agent's dispatch was once missed by every
# prose pass because it sat in agents/ (since v16.4.0 no agent can dispatch, but the scan
# stays); the build's step files in context/build-steps/ hold most of /sparkle:build's
# dispatches, and until v16.4.1 a misspelled name there passed.
for f in "$ROOT"/commands/*.md "$ROOT"/agents/*.md "$ROOT"/context/*.md "$ROOT"/context/*/*.md; do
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

  # A4: every dispatch's description starts with what it runs at. A dispatch is a
  # `subagent_type:` line plus the lines under it up to a blank line, a code fence, the next
  # dispatch or six lines; the first model:, effort: and description: in that window are its.
  # A placeholder type (`sparkle:<agent-name>`) or a name no agent declares is skipped (A2
  # reports the latter).
  while IFS=$'\t' read -r at agent mo ef desc; do
    [ -n "$at" ] || continue
    if [ "$agent" = build-tdd-agent ]; then
      want="<me>"
    else
      if [ -n "${AGENT_MODEL[$agent]+x}" ]; then
        [ "$mo" != "-" ] || mo="${AGENT_MODEL[$agent]}"
        [ "$ef" != "-" ] || ef="${AGENT_EFFORT[$agent]}"
      fi
      # Without both values there is nothing to compare (L4 or L5 reports it).
      case "$mo" in opus) ml=O ;; sonnet) ml=S ;; haiku) ml=H ;; *) continue ;; esac
      case "$ef" in low) el=L ;; medium) el=M ;; high) el=H ;; *) continue ;; esac
      want="$ml$el"
    fi
    if [ "$desc" = "-" ]; then
      report "A4 $cmd:$at: dispatch of $agent has no description: it must start \"$want $DOT \""
    elif [[ "$desc" != "$want $DOT "* ]]; then
      report "A4 $cmd:$at: dispatch of $agent has description \"$desc\": it must start \"$want $DOT \" (what the dispatch runs at)"
    fi
  done < <(tr -d '\r' < "$f" | awk '
    function flush() { if (cur != "") printf "%d\t%s\t%s\t%s\t%s\n", at, cur, (mo == "" ? "-" : mo), (ef == "" ? "-" : ef), (de == "" ? "-" : de); cur = "" }
    {
      if (match($0, /subagent_type:[[:space:]]*"?(sparkle:[a-z0-9-]+|[A-Za-z][A-Za-z0-9_-]*)/)) {
        s = substr($0, RSTART, RLENGTH); sub(/^subagent_type:[[:space:]]*"?/, "", s); sub(/^sparkle:/, "", s)
        flush()
        if (s != "sparkle") { cur = s; at = NR; left = 6; mo = ""; ef = ""; de = "" }
      } else if (cur != "" && ($0 ~ /^[[:space:]]*$/ || $0 ~ /^[[:space:]]*```/)) { flush(); next }
      if (cur != "") {
        if (mo == "" && match($0, /model:[[:space:]]*"?(haiku|sonnet|opus)/)) { mo = substr($0, RSTART, RLENGTH); sub(/^model:[[:space:]]*"?/, "", mo) }
        if (ef == "" && match($0, /effort:[[:space:]]*"?(low|medium|high)/)) { ef = substr($0, RSTART, RLENGTH); sub(/^effort:[[:space:]]*"?/, "", ef) }
        if (de == "" && match($0, /description:[[:space:]]*"[^"]*"/)) { de = substr($0, RSTART, RLENGTH); sub(/^description:[[:space:]]*"/, "", de); sub(/"$/, "", de) }
        if (left-- <= 0) flush()
      }
    }
    END { flush() }')

  # A5: every dispatch pins `run_in_background: false` (context/subagent-dispatch.md rule 1).
  # A dispatch site is the same window A4 reads: a `subagent_type:` line plus the lines under
  # it up to a blank line, a code fence, the next `subagent_type:` or six lines; the pin must
  # sit in that window (a table row or a one-line "Dispatch:" carries it on its own line). A
  # placeholder type (`sparkle:design-<phase>-agent` reads as `design-`) is a documentation
  # example, not a site. Without the pin Claude Code may run the agent in the background, its
  # hand-back then starts a new turn, and a command's `model:` frontmatter no longer holds.
  while IFS=$'\t' read -r at agent pinned; do
    [ -n "$at" ] || continue
    [ "$pinned" = yes ] || report "A5 $cmd:$at: dispatch of $agent does not pin run_in_background: false (context/subagent-dispatch.md rule 1)"
  done < <(tr -d '\r' < "$f" | awk '
    function flush() { if (cur != "") printf "%d\t%s\t%s\n", at, cur, (pin ? "yes" : "no"); cur = "" }
    {
      if (match($0, /subagent_type:[[:space:]]*"?(sparkle:[a-z0-9-]+|[A-Za-z][A-Za-z0-9_-]*)/)) {
        s = substr($0, RSTART, RLENGTH); sub(/^subagent_type:[[:space:]]*"?/, "", s); sub(/^sparkle:/, "", s)
        flush()
        if (s != "sparkle" && s !~ /-$/) { cur = s; at = NR; left = 6; pin = 0 }
      } else if (cur != "" && ($0 ~ /^[[:space:]]*$/ || $0 ~ /^[[:space:]]*```/)) { flush(); next }
      if (cur != "") {
        if ($0 ~ /run_in_background[`"]?:?[[:space:]]*`?false/) pin = 1
        if (left-- <= 0) flush()
      }
    }
    END { flush() }')
done

if [ "$fail" -eq 1 ]; then
  echo "VERDICT: FAIL"
  exit 1
fi

# --- --map: the capability map ----------------------------------------------------
#
# Three checks of its own, all fail-closed, all about the shape table agreeing with
# the roster A1 just walked:
#
#   M1  a registered agent with no shape row   — an agent nobody classified
#   M2  a shape row naming no registered agent — a row that outlived its agent
#   M3  a shape outside the closed set         — a typo, or a sixth shape smuggled in
#
# The map itself judges nothing beyond that. The tool-grant column is a normalized
# fingerprint, and two agents in ONE shape sharing ONE fingerprint is the duplication
# signal the map exists to surface — computed, not asserted, so it cannot be a
# reviewer's impression.
if [ "$MODE" = map ]; then
  SHAPES_DOC="$ROOT/context/capability-shapes.md"
  [ -f "$SHAPES_DOC" ] || { echo "agent-registry-guard: no context/capability-shapes.md under $ROOT — --map has no shape vocabulary to read" >&2; exit 2; }

  # The lines of the first fenced block following <marker>. Same idiom as
  # scripts/lib/taxonomy-sets.sh: the closed set lives in a document a human can
  # argue with, and the script parses it rather than restating it.
  extract_block() {
    awk -v m="$1" '
      !seen { if (index($0, m)) seen=1; next }
      !inb  { if ($0 ~ /^```/) inb=1; next }
      /^```/ { exit }
      { print }
    ' "$SHAPES_DOC"
  }

  shapes=$(extract_block "ALLOWED SHAPES (exact strings, case-sensitive):" | awk 'NF { print $1 }')
  [ -n "$shapes" ] || { echo "agent-registry-guard: parsed zero shapes from $SHAPES_DOC — its format may have changed" >&2; exit 2; }

  declare -A SHAPE_OF
  rows=$(extract_block "AGENT SHAPES (agent -> shape):" | awk 'NF')
  [ -n "$rows" ] || { echo "agent-registry-guard: parsed zero agent-shape rows from $SHAPES_DOC — its format may have changed" >&2; exit 2; }

  mapfail=0
  mapreport() { mapfail=1; printf '  - %s\n' "$1"; }

  while read -r agent shape _rest; do
    [ -n "$agent" ] || continue
    case " $names " in
      *" $agent "*) ;;
      *) mapreport "M2 capability-shapes.md: row for '$agent', but agents/$agent.md declares no such name"; continue ;;
    esac
    case " $(printf '%s\n' $shapes | tr '\n' ' ') " in
      *" $shape "*) ;;
      *) mapreport "M3 $agent: shape '$shape' is not in the closed set" ;;
    esac
    SHAPE_OF[$agent]="$shape"
  done <<EOF
$rows
EOF

  for a in $names; do
    [ -n "${SHAPE_OF[$a]}" ] || mapreport "M1 $a: no row in capability-shapes.md — every agent is classified, or the map is a partial view claiming to be whole"
  done

  if [ "$mapfail" -eq 1 ]; then
    echo "VERDICT: FAIL"
    exit 1
  fi

  # A stable short id per DISTINCT normalized tool grant, assigned in first-seen
  # order over a sorted roster. A hash would collide silently; this cannot.
  declare -A GRANT_ID
  grant_n=0
  norm_tools() { printf '%s' "$1" | tr ',' '\n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep -v '^$' | sort | tr '\n' ',' | sed 's/,$//'; }

  # Each agent's grant is normalized ONCE into GRANT_OF. The table and the
  # duplicate-pair scan below used to call norm_tools (five processes) again
  # for every agent, for every shape, twice over — ~2,000 processes for the
  # ~40-agent roster to print one table.
  declare -A GRANT_OF
  sorted=$(printf '%s\n' $names | sort)
  for a in $sorted; do
    g=$(norm_tools "${AGENT_TOOLS[$a]}")
    GRANT_OF[$a]="$g"
    if [ -z "${GRANT_ID[$g]}" ]; then
      grant_n=$((grant_n + 1))
      GRANT_ID[$g]="G$grant_n"
    fi
  done

  echo "CAPABILITY MAP — $(printf '%s' "$names" | wc -w) agents, keyed on what they do"
  echo "Shapes: $ROOT/context/capability-shapes.md   Generated by: agent-registry-guard.sh --map"
  echo

  for shape in $shapes; do
    count=0
    for a in $sorted; do [ "${SHAPE_OF[$a]}" = "$shape" ] && count=$((count + 1)); done
    printf '%s (%d)\n' "$shape" "$count"
    printf '  %-32s %-31s %-7s %-5s %s\n' AGENT "OWNING COMMAND" MODEL GRANT TOOLS
    for a in $sorted; do
      [ "${SHAPE_OF[$a]}" = "$shape" ] || continue
      g="${GRANT_OF[$a]}"
      n_tools=0
      [ -n "$g" ] && { commas="${g//[!,]/}"; n_tools=$(( ${#commas} + 1 )); }
      printf '  %-32s %-31s %-7s %-5s %d\n' \
        "$a" "${AGENT_CMD[$a]:-(none declared)}" "${AGENT_MODEL[$a]}" "${GRANT_ID[$g]}" \
        "$n_tools"
    done
    echo
  done

  echo "SAME SHAPE, SAME TOOL GRANT — agents whose capability and permissions are indistinguishable"
  echo "  (a merge candidate, or a difference that ought to show up in the grant and does not)"
  found_pair=0
  for shape in $shapes; do
    for gid in $(for a in $sorted; do [ "${SHAPE_OF[$a]}" = "$shape" ] && printf '%s\n' "${GRANT_ID[${GRANT_OF[$a]}]}"; done | sort | uniq -d); do
      members=""
      for a in $sorted; do
        [ "${SHAPE_OF[$a]}" = "$shape" ] || continue
        [ "${GRANT_ID[${GRANT_OF[$a]}]}" = "$gid" ] && members="${members:+$members }$a"
      done
      printf '  %-11s %-5s %s\n' "$shape" "$gid" "$members"
      found_pair=1
    done
  done
  [ "$found_pair" -eq 1 ] || echo "  (none)"

  echo
  echo "VERDICT: PASS"
  exit 0
fi

echo "agent-registry-guard: $(printf '%s' "$names" | wc -w) agents registered, all dispatches resolve"
echo "VERDICT: PASS"
exit 0
