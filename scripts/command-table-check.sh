#!/usr/bin/env bash
# Fails when a command table and commands/*.md disagree. A drift detector in the
# model-tier-lint.sh family (ROADMAP.md Phase 52): each table restates every command's
# `description:` frontmatter, which is what the slash menu shows, and copies of one fact
# drift. Before v6.0.1 CLAUDE.md's table had lost /sparkle:c4 and /sparkle:rules-index entirely.
#
# Three copies, checked the same way (ROADMAP.md Phase 94 extended it past CLAUDE.md):
#   CLAUDE.md                     `## Commands`   the contributor's table
#   README.md                     `### Commands`  the user's table
#   templates/CLAUDE-template.md  `### Commands`  the table /sparkle:ignite copies into a project
# A table is the rows under the first heading named `Commands` (any level), up to the next heading.
#
#   T1  every command file has exactly one row in each table, and every row names a real
#       command file. A subcommand row (`/sparkle:ignite e2e`) needs only its command's file:
#       a subcommand has no frontmatter, so its Purpose is the table's own.
#   T2  a command row's Purpose cell equals that file's `description:` exactly. The tables wrap
#       /sparkle:<name> in backticks and the frontmatter does not, so backticks are removed
#       from both sides before comparing; nothing else is normalised.
#
# Checked rather than generated. Each table carries what no frontmatter holds (README's Tasks
# column, the subcommand rows, its own order), so a generator would have to read those back out
# of the table it rewrites. Purpose is the only copied cell, and a T2 failure prints both texts.
#
# Until 17.0.0 a T3 exempted the `plan` and `ship` redirect stubs from T1. Both stubs were
# deleted in 17.0.0, so every command file now needs a row; there is no exemption.
#
# The Tasks column has no home in the frontmatter and is not checked.
#
# Usage: command-table-check.sh [repo-root]     (defaults to the repo this script lives in)
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = PASS, 1 = FAIL (prints every disagreement), 2 = usage/error.

set -o pipefail

ROOT=""
while [ $# -gt 0 ]; do
  case "$1" in
    -*) echo "command-table-check: unknown flag '$1' -- this gate has no flags" >&2; exit 2 ;;
    *) [ -z "$ROOT" ] || { echo "command-table-check: usage: command-table-check.sh [repo-root]" >&2; exit 2; }
       ROOT="$1" ;;
  esac
  shift
done
if [ -z "$ROOT" ]; then
  ROOT=$(cd "$(dirname "$0")/.." 2>/dev/null && pwd) || { echo "command-table-check: cannot resolve repo root" >&2; exit 2; }
fi
DOCS=(CLAUDE.md README.md templates/CLAUDE-template.md)
[ -d "$ROOT/commands" ] || { echo "command-table-check: $ROOT/commands not found" >&2; exit 2; }
for rel in "${DOCS[@]}"; do
  [ -f "$ROOT/$rel" ] || { echo "command-table-check: $ROOT/$rel not found" >&2; exit 2; }
done

fail=0
report() { fail=1; printf '  - %s\n' "$1"; }

# Frontmatter descriptions, with backticks removed: "name<TAB>description".
declare -A DESC
for f in "$ROOT"/commands/*.md; do
  [ -f "$f" ] || continue
  name=$(basename "$f" .md)
  d=$(tr -d '\r' < "$f" | awk '
    NR == 1 { if ($0 != "---") exit; next }
    $0 == "---" { exit }
    /^description:/ { sub(/^description:[ ]*/, ""); print; exit }')
  d=${d//\`/}
  if [ -z "$d" ]; then report "T1 commands/$name.md has no description: line"; continue; fi
  DESC["$name"]="$d"
done
ncmd=${#DESC[@]}

# check_doc <repo-relative path> -- T1 and T2 over one table. Exits 2 on a table with no
# rows: an empty check must not pass.
total_rows=0
check_doc() {
  local rel="$1" DOC="$ROOT/$1" name purpose base nrows=0
  local -A SEEN=()
  # Table rows: "name<TAB>purpose", read between the Commands heading and the next heading.
  # Cells are split on `|`, so the Purpose is the second cell whatever the column count.
  while IFS=$'\t' read -r name purpose; do
    nrows=$((nrows + 1))
    purpose=${purpose//\`/}
    if [ "${name#* }" != "$name" ]; then
      base=${name%% *}
      [ -n "${DESC[$base]+x}" ] || report "T1 $rel: subcommand row /sparkle:$name has no commands/$base.md"
      continue
    fi
    SEEN["$name"]=$(( ${SEEN["$name"]:-0} + 1 ))
    if [ -z "${DESC[$name]+x}" ]; then
      report "T1 $rel: table row /sparkle:$name has no commands/$name.md"
    elif [ "$purpose" != "${DESC[$name]}" ]; then
      report "T2 $rel: /sparkle:$name Purpose differs from its description:"
      printf '      table:       %s\n      description: %s\n' "$purpose" "${DESC[$name]}"
    fi
  done < <(tr -d '\r' < "$DOC" | awk -F'|' '
    /^#+ Commands[ ]*$/ { on = 1; next }
    on && /^#/ { exit }
    on && /^\| `\/sparkle:/ {
      name = $2; sub(/^ `\/sparkle:/, "", name); sub(/`.*/, "", name)
      purpose = $3; sub(/^ +/, "", purpose); sub(/ +$/, "", purpose)
      print name "\t" purpose
    }')

  [ "$nrows" -gt 0 ] || { echo "command-table-check: no command rows under a Commands heading in $DOC" >&2; exit 2; }
  total_rows=$((total_rows + nrows))

  for name in "${!SEEN[@]}"; do
    [ "${SEEN[$name]}" -le 1 ] || report "T1 $rel: /sparkle:$name has ${SEEN[$name]} rows, expected 1"
  done
  for name in "${!DESC[@]}"; do
    [ -n "${SEEN[$name]:-}" ] || report "T1 commands/$name.md has no row in $rel's table"
  done
}

for rel in "${DOCS[@]}"; do check_doc "$rel"; done

if [ "$fail" -eq 0 ]; then
  echo "command-table-check: PASS ($total_rows rows in ${#DOCS[@]} tables, $ncmd commands)"
  exit 0
fi
echo "command-table-check: FAIL"
exit 1
