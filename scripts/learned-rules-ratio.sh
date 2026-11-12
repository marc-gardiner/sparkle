#!/usr/bin/env bash
# The learning step's learned-rules line: rules by `kind`, checks landed, rules retired
# (ROADMAP.md Phase 88, the cheap half).
#
# Phase 88's measure of success is learned rules falling while checks rise. This prints the
# numbers that measure it, read from the rule files, so nothing in the line is a model's count:
#
#   - Learned rules: <n> active (checkable <c>, judgment <j>, of which <u> unclassified); checks landed this task: <k>; rules retired for a check this task: <r>. <note>
#
#   active      a rule file under <learned-dir> with frontmatter whose `superseded_by` is empty,
#               `null` or `~`: the rules scripts/rules-index.sh indexes (it skips the others).
#   kind        `kind: checkable` or `kind: judgment`, set by the learning step (context/learning.md).
#               Anything else, or none, is unclassified and counts as judgment: a legacy rule
#               changes nothing until it is looked at (context/learning.md § Classify each rule).
#   retired     a rule whose `superseded_by` is `check:<path>` now and was not at --base (the
#               file was absent there, or named something else).
#   landed      the distinct `<path>`s those retired rules name.
#
# No Sparkle step sets `superseded_by: check:<path>` yet: the check-proposal and retirement flow
# waits for a project with a real corpus of rules (ROADMAP.md Phase 88). Until it lands, the last
# two numbers are 0, and the line says why rather than reading them from anywhere else.
#
# Usage:
#   learned-rules-ratio.sh --base <ref> <learned-dir>
#     --base <ref>   the rules before this task: the learning branch's tip before this run's
#                    commit. Read through git, by blob id, never from a working tree.
#     <learned-dir>  .sparkle/agent-rules/_learned in the learning checkout (after this task's
#                    edits). It may not exist: no rules yet.
#
# Exit 0 = printed. 2 = usage error.

set -uo pipefail

die() { printf 'learned-rules-ratio: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/rule-frontmatter.sh
. "$SCRIPT_DIR/lib/rule-frontmatter.sh"

BASE=""; DIR=""
while [ $# -gt 0 ]; do
  case "$1" in
    --base) [ $# -ge 2 ] || die "--base requires a git ref"; BASE="$2"; shift 2 ;;
    --*) die "unknown flag '$1' — the only flag is --base" ;;
    *) [ -z "$DIR" ] || die "too many arguments"; DIR="$1"; shift ;;
  esac
done
[ -n "$BASE" ] && [ -n "$DIR" ] || die "usage: learned-rules-ratio.sh --base <ref> <learned-dir>"

NOTE="The last two read superseded_by: check:<path>, which no Sparkle step sets yet."

if [ ! -d "$DIR" ]; then
  printf -- '- Learned rules: 0 active (no _learned/ folder); checks landed this task: 0; rules retired for a check this task: 0. %s\n' "$NOTE"
  exit 0
fi
git -C "$DIR" rev-parse --git-dir >/dev/null 2>&1 || die "not inside a git repository: $DIR"
# A commit id, because Git Bash rewrites an argument like `fix/x:path` before git sees it.
BASE_ID=$(git -C "$DIR" rev-parse --verify --quiet "$BASE^{commit}" 2>/dev/null) || die "not a commit: $BASE"

# frontmatter -- stdin: a file. Prints its frontmatter without the `---` lines; exit 1 when the
# first line is not `---` (rules-index.sh does not index such a file, so it is not a rule).
frontmatter() {
  tr -d '\r' | awk 'NR == 1 { if ($0 != "---") exit 1; next } /^---$/ { exit } { print }'
}

# is_retired <superseded_by value> -- 0 when the value retires the rule, as rules-index.sh reads it.
is_retired() { [ -n "$1" ] && [ "$1" != "null" ] && [ "$1" != "~" ]; }

# The rules at --base, by path relative to <learned-dir>: their `superseded_by`.
declare -A BASE_SUP
while IFS=$'\t' read -r -d '' meta path; do
  oid="${meta##* }"
  case "$path" in *.md) ;; *) continue ;; esac
  fm=$(git -C "$DIR" cat-file blob "$oid" 2>/dev/null | frontmatter) || continue
  BASE_SUP[$path]=$(fm_scalar "$fm" superseded_by)
done < <(git -C "$DIR" ls-tree -r -z "$BASE_ID" -- . 2>/dev/null)

active=0; checkable=0; judgment=0; unclassified=0; retired=0; landed=0
declare -A LANDED
while IFS= read -r rel; do
  fm=$(frontmatter < "$DIR/$rel") || continue
  sup=$(fm_scalar "$fm" superseded_by)
  if is_retired "$sup"; then
    case "$sup" in
      check:?*)
        case "${BASE_SUP[$rel]-}" in
          check:?*) ;;
          *) retired=$((retired + 1))
             [ -n "${LANDED[${sup#check:}]-}" ] || { LANDED[${sup#check:}]=1; landed=$((landed + 1)); } ;;
        esac ;;
    esac
    continue
  fi
  active=$((active + 1))
  case "$(fm_scalar "$fm" kind)" in
    checkable) checkable=$((checkable + 1)) ;;
    judgment)  judgment=$((judgment + 1)) ;;
    *)         judgment=$((judgment + 1)); unclassified=$((unclassified + 1)) ;;
  esac
done < <(cd "$DIR" && find . -type f -name '*.md' 2>/dev/null | sed 's#^\./##' | sort)

printf -- '- Learned rules: %s active (checkable %s, judgment %s, of which %s unclassified); checks landed this task: %s; rules retired for a check this task: %s. %s\n' \
  "$active" "$checkable" "$judgment" "$unclassified" "$landed" "$retired" "$NOTE"
exit 0
