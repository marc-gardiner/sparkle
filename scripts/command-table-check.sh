#!/usr/bin/env bash
# Fails when CLAUDE.md's `## Commands` table and commands/*.md disagree. A drift detector in
# the model-tier-lint.sh family (ROADMAP.md Phase 52): the table restates each command's
# `description:` frontmatter, which is what the slash menu shows, and two copies of one fact
# drift. Before v6.0.1 the table had lost /sparkle:c4 and /sparkle:rules-index entirely.
#
#   T1  every command file has exactly one row, and every row names a real command file.
#   T2  a row's Purpose cell equals that file's `description:` exactly. The table wraps
#       /sparkle:<name> in backticks and the frontmatter does not, so backticks are removed
#       from both sides before comparing; nothing else is normalised.
#   T3  the redirect files are named below, not detected. A file is exempt from T1 only if it
#       is listed here AND its description starts "Moved to "; a "Moved to" file that is not
#       listed, or a listed file that no longer says so, fails. So no real command can be
#       exempted by its wording alone.
#
# The third column (Tasks) has no home in the frontmatter and is not checked.
#
# Usage: command-table-check.sh [repo-root]     (defaults to the repo this script lives in)
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = PASS, 1 = FAIL (prints every disagreement), 2 = usage/error.

set -o pipefail

REDIRECTS="plan ship"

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
DOC="$ROOT/CLAUDE.md"
[ -d "$ROOT/commands" ] || { echo "command-table-check: $ROOT/commands not found" >&2; exit 2; }
[ -f "$DOC" ] || { echo "command-table-check: $DOC not found" >&2; exit 2; }

fail=0
report() { fail=1; printf '  - %s\n' "$1"; }

# Frontmatter descriptions, with backticks removed: "name<TAB>description".
declare -A DESC
ncmd=0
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

declare -A REDIR
for r in $REDIRECTS; do REDIR["$r"]=1; done
for name in "${!DESC[@]}"; do
  case "${DESC[$name]}" in
    "Moved to "*) [ -n "${REDIR[$name]:-}" ] || report "T3 commands/$name.md says \"Moved to\" but is not in the redirect list of this script" ;;
    *) [ -z "${REDIR[$name]:-}" ] || report "T3 commands/$name.md is in the redirect list but its description does not start \"Moved to \"" ;;
  esac
done

# Table rows: "name<TAB>purpose", read between the `## Commands` heading and the next heading.
declare -A SEEN
nrows=0
while IFS=$'\t' read -r name purpose; do
  nrows=$((nrows + 1))
  purpose=${purpose//\`/}
  SEEN["$name"]=$(( ${SEEN["$name"]:-0} + 1 ))
  if [ -z "${DESC[$name]+x}" ]; then
    report "T1 table row /sparkle:$name has no commands/$name.md"
  elif [ -n "${REDIR[$name]:-}" ]; then
    report "T1 table row /sparkle:$name is a redirect file and must not be listed"
  elif [ "$purpose" != "${DESC[$name]}" ]; then
    report "T2 /sparkle:$name Purpose differs from its description:"
    printf '      table:       %s\n      description: %s\n' "$purpose" "${DESC[$name]}"
  fi
done < <(tr -d '\r' < "$DOC" | awk '
  /^## Commands[ ]*$/ { on = 1; next }
  on && /^#/ { exit }
  on && /^\| `\/sparkle:/ {
    line = $0
    sub(/^\| `\/sparkle:/, "", line)
    name = line; sub(/`.*/, "", name)
    rest = line; sub(/^[^|]*\| /, "", rest)
    purpose = rest; sub(/ \| [^|]*\|[ ]*$/, "", purpose)
    print name "\t" purpose
  }')

[ "$nrows" -gt 0 ] || { echo "command-table-check: no command rows under '## Commands' in $DOC" >&2; exit 2; }

for name in "${!SEEN[@]}"; do
  [ "${SEEN[$name]}" -le 1 ] || report "T1 /sparkle:$name has ${SEEN[$name]} rows, expected 1"
done
for name in "${!DESC[@]}"; do
  [ -z "${REDIR[$name]:-}" ] || continue
  ncmd=$((ncmd + 1))
  [ -n "${SEEN[$name]:-}" ] || report "T1 commands/$name.md has no row in CLAUDE.md's table"
done

if [ "$fail" -eq 0 ]; then
  echo "command-table-check: PASS ($nrows rows, $ncmd commands, ${#REDIR[@]} redirects)"
  exit 0
fi
echo "command-table-check: FAIL"
exit 1
