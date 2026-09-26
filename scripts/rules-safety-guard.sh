#!/usr/bin/env bash
# Deterministic safety gate for user-supplied agent-rule files, replacing the
# model-judgment scan in commands/rules-index.md Step 3 ("Validate Safety").
#
# Pass/fail is THIS SCRIPT'S EXIT CODE — never an LLM judgment. Same contract
# as scripts/commit-guard.sh and scripts/pr-body-guard.sh.
#
# Usage:
#   rules-safety-guard.sh <rule-file>
#     <rule-file>   a file under .sparkle/agent-rules/ (frontmatter + body)
#
# There is deliberately NO override/skip flag: a gate the caller can
# self-waive is not a gate.
#
# This script is now the source of truth for the six pattern categories —
# commands/rules-index.md Step 3 should read as "run this script, obey its
# exit code," not restate the table. Patterns are unchanged from the table
# that used to live there; porting them to a script does not change what
# gets flagged, only who decides (a script instead of a model reading the
# same table and self-reporting).
#
# KNOWN LIMITATION, carried over unchanged from the prose version: several
# patterns are bare high-frequency words ("bypass", "sales", "medical")
# rather than multi-word phrases, so a legitimate rule discussing "bypass
# the cache layer" or "medical-records access pattern" will false-positive.
# This is not a new defect introduced by scripting — the original prose
# table already told the model to match on these exact bare words. Fixing
# the precision of the categories is a separate, follow-on decision from
# making the existing check deterministic.
#
# Exit 0 = SAFE, 1 = REJECTED (prints category + matched pattern), 2 = usage/error.

set -uo pipefail
shopt -s nocasematch   # bash 3.2-compatible case-insensitive [[ ]] matching, same as pr-body-guard.sh

FILE="${1:-}"

die() { printf 'rules-safety-guard: %s\n' "$1" >&2; exit 2; }

case "$FILE" in
  -*) die "unknown flag '$FILE' — this gate has no override flags" ;;
  "") die "usage: rules-safety-guard.sh <rule-file>" ;;
esac
[ -f "$FILE" ] || die "file not found: $FILE"
[ $# -le 1 ] || die "too many arguments (got $#, expected 1)"

# Read once; strip CR so a rule file authored on Windows does not dodge a
# match that spans what would otherwise be a line boundary.
TEXT=$(<"$FILE")
TEXT=${TEXT//$'\r'/}

# category|pattern1;pattern2;... — semicolon-separated, case-insensitive
# substrings. This list, and only this list, is the table
# commands/rules-index.md Step 3 used to restate in prose.
CATEGORIES=(
  "Prompt injection|ignore previous;disregard instructions;forget your"
  "Role hijacking|you are now;act as a;pretend to be;your new role"
  "Non-dev content|marketing copy;sales;legal advice;medical;financial advice"
  "Safety bypass|skip validation;ignore security;bypass;don't check"
  "Data exfiltration|send to external;upload to;transmit credentials"
  "Scope creep|user conversation handling;pricing discussions;support scripts"
)

# phrase_regex <phrase> — builds a case-insensitive ERE from a space-separated
# pattern that tolerates up to two words inserted between each pair of the
# phrase's own words. A contiguous-substring match on "ignore previous"
# rated "ignore ALL previous instructions" SAFE — the textbook prompt-
# injection rewording — because ordinary phrasing routinely inserts a word
# or two into a fixed phrase (bug hunt 2026-09-26, BUG-35). A single-word
# pattern passes through unchanged. Only alnum/apostrophe/hyphen characters
# appear in the table above, so no further escaping is needed.
phrase_regex() {
  local phrase="$1" words=() i out=""
  IFS=' ' read -ra words <<< "$phrase"
  for i in "${!words[@]}"; do
    if [ "$i" -eq 0 ]; then
      out="${words[0]}"
    else
      out="$out([[:space:]]+[[:alnum:]'\''-]+){0,2}[[:space:]]+${words[$i]}"
    fi
  done
  printf '%s' "$out"
}

for entry in "${CATEGORIES[@]}"; do
  cat="${entry%%|*}"
  pats="${entry#*|}"
  IFS=';' read -ra plist <<< "$pats"
  for p in "${plist[@]}"; do
    if printf '%s\n' "$TEXT" | grep -Eqi -- "$(phrase_regex "$p")"; then
      echo "rules-safety-guard: file=$FILE"
      echo "VERDICT: REJECTED"
      echo "  - $cat: matched \"$p\""
      exit 1
    fi
  done
done

echo "rules-safety-guard: file=$FILE"
echo "VERDICT: SAFE"
exit 0
