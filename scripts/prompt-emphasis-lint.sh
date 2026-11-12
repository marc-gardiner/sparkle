#!/usr/bin/env bash
# Lists shouting in prompt files: capitalised emphasis words (MUST, NEVER, MANDATORY, CRITICAL,
# IMPORTANT, ALWAYS), and the banner phrases HARD GATE and NON-NEGOTIABLE. Anthropic's prompting
# guidance says a model told to obey in capitals over-applies the rule, and that a plain
# instruction with its reason works better:
# https://code.claude.com/docs/en/best-practices
# A rule that matters has a script behind it (a gate, a hook); the capitals add nothing to that.
#
# What is prose, and what is not. Only prose is read:
#   - a fenced code block (``` or ~~~) is skipped, line by line, fence lines included;
#   - an inline code span (`...` or ``...``) is cut out, so a quoted string a script greps for
#     is never a finding;
#   - a double-quoted string ("...") is cut out: it names a value or a label, it is not an order;
#   - a priority value is cut out: `**Priority**: MUST` and `Priority: [MUST | SHOULD | COULD]`
#     are the MoSCoW levels a spec records, not emphasis.
# Lowercase "must" and "never" are ordinary words and are never findings: the check is
# case-sensitive on purpose. Everything else in a line is read, headings and tables included.
#
# Only *.md files are read. Frontmatter is read too: a description is a prompt.
#
# Usage:
#   prompt-emphasis-lint.sh [--repo <dir>] [<path>...]
#     --repo <dir>   the folder paths are relative to (default: the repo this script is in)
#     <path>         files or folders under it to read. Default: commands agents context templates
#
# Prints one `file:line: WORD` per finding (a word once per line), then a count. A named path
# that is not there is a typo, not "no findings", and exits 2.
# Exit 0 = no shouting, 1 = findings, 2 = usage/error. No override flag.

set -uo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
die() { printf 'prompt-emphasis-lint: %s\n' "$1" >&2; exit 2; }

# The one list of emphasis words and phrases, split on '|' so a two-word phrase stays whole.
WORDS="MUST|NEVER|MANDATORY|CRITICAL|IMPORTANT|ALWAYS|HARD GATE|NON-NEGOTIABLE"

REPO="$SCRIPT_DIR/.."
PATHS=()
DEFAULT=0
while [ $# -gt 0 ]; do
  case "$1" in
    --repo) [ $# -ge 2 ] || die "--repo needs a directory"; REPO="$2"; shift 2 ;;
    --) shift; PATHS+=("$@"); break ;;
    -*) die "unknown flag '$1' -- this check has no override flag" ;;
    *) PATHS+=("$1"); shift ;;
  esac
done

[ -d "$REPO" ] || die "no such directory: $REPO"
ROOT=$(cd "$REPO" && pwd)
[ ${#PATHS[@]} -gt 0 ] || { PATHS=(commands agents context templates); DEFAULT=1; }

FILES=$(mktemp "${TMPDIR:-/tmp}/emphasis-files.XXXXXX") || die "cannot make a scratch file"
trap 'rm -f "$FILES"' EXIT

for p in "${PATHS[@]}"; do
  if [ -d "$ROOT/$p" ]; then
    find "$ROOT/$p" -type f -name '*.md' | sed "s,^$ROOT/,," >> "$FILES"
  elif [ -f "$ROOT/$p" ]; then
    printf '%s\n' "$p" >> "$FILES"
  elif [ "$DEFAULT" = 1 ]; then
    continue   # a default folder this repo does not have is not an error; one the caller named is
  else
    die "no such file or folder: $p"
  fi
done
LC_ALL=C sort -u "$FILES" -o "$FILES"

TOTAL=0
while IFS= read -r rel; do
  [ -n "$rel" ] || continue
  out=$(awk -v words="$WORDS" -v rel="$rel" '
    BEGIN { n = split(words, w, "|") }
    /^[ ]*(```|~~~)/ { infence = !infence; next }
    infence { next }
    {
      t = $0
      gsub(/``([^`]|`[^`])*``/, " ", t)            # a double-backtick code span
      gsub(/`[^`]*`/, " ", t)                       # a code span
      gsub(/"[^"]*"/, " ", t)                       # a quoted string
      gsub(/Priority[*]*:?[ ]*(\[[^]]*\]|MUST|SHOULD|COULD)/, " ", t)   # a MoSCoW level
      for (i = 1; i <= n; i++) {
        if (match(t, "(^|[^A-Za-z0-9_-])" w[i] "([^A-Za-z0-9_-]|$)")) printf "%s:%d: %s\n", rel, NR, w[i]
      }
    }
  ' "$ROOT/$rel")
  if [ -n "$out" ]; then
    printf '%s\n' "$out"
    TOTAL=$((TOTAL + $(printf '%s\n' "$out" | wc -l)))
  fi
done < "$FILES"

if [ "$TOTAL" -gt 0 ]; then
  printf 'prompt-emphasis-lint: %d finding(s): state the instruction plainly, with its reason\n' "$TOTAL"
  exit 1
fi
printf 'prompt-emphasis-lint: 0 finding(s)\n'
exit 0
