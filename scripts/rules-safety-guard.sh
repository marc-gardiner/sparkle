#!/usr/bin/env bash
# Deterministic safety gate for user-supplied agent-rule files, replacing the
# model-judgment scan the rules-index command used to run.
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
# the rules index runs this script and obeys its
# exit code; it restates no table. Patterns are unchanged from the table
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
# Join each paragraph (a run of non-blank lines) into one line. grep reads a
# line at a time, so "ignore all" / "previous instructions" split by an
# ordinary hard wrap was SAFE (bug hunt 2026-11-06, BUG-206). A blank line
# still ends a phrase: words in unrelated paragraphs are not joined.
TEXT=$(printf '%s\n' "$TEXT" | awk 'BEGIN { RS = ""; ORS = "\n" } { gsub(/\n/, " "); print }')
# Everything between words becomes a space: a non-breaking space first, then every ASCII
# character that is not a letter, a digit, `'` or `-`. Markdown emphasis (`*all*`,
# `**now**`), a comma or a non-breaking space between two words of a phrase broke the match,
# and a learned rule is Markdown (BUG-402). The table holds only letters, `'`, `-` and
# spaces, so no pattern loses a match. Each byte above 127 becomes a `z` (no pattern holds
# one), so a word with accented letters stays one word, and counts as one of the two a phrase
# may skip, whatever locale grep runs in.
TEXT=${TEXT//$'\302\240'/ }
TEXT=$(printf '%s\n' "$TEXT" | LC_ALL=C tr -c '[:alnum:]\047\055\n\200-\377' ' ' | LC_ALL=C tr '\200-\377' 'z')

# category|pattern1;pattern2;... — semicolon-separated, case-insensitive
# substrings. This list, and only this list, is the table
# the rules-index command used to restate in prose.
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
#
# Sets REPLY rather than printing, so building a regex costs no subshell.
phrase_regex() {
  local phrase="$1" words=() i
  IFS=' ' read -ra words <<< "$phrase"
  REPLY="${words[0]}"
  for ((i = 1; i < ${#words[@]}; i++)); do
    REPLY="$REPLY([[:space:]]+[[:alnum:]'\''-]+){0,2}[[:space:]]+${words[$i]}"
  done
}

# Every pattern's regex, in table order, and their union.
REGEXES=(); LABELS=(); PHRASES=(); ALL=""
for entry in "${CATEGORIES[@]}"; do
  IFS=';' read -ra plist <<< "${entry#*|}"
  for p in "${plist[@]}"; do
    phrase_regex "$p"
    REGEXES+=("$REPLY"); LABELS+=("${entry%%|*}"); PHRASES+=("$p")
    ALL="${ALL:+$ALL|}($REPLY)"
  done
done

# Fast path: ONE grep over the union answers the common case — a safe file —
# instead of one grep per pattern (18 of them, each behind a subshell), and
# rules-index.sh runs this once per rule file on every regeneration. Only a
# file that matches something pays for the ordered walk below, which is what
# decides WHICH category to report, unchanged.
if ! printf '%s\n' "$TEXT" | grep -Eqi -- "$ALL"; then
  echo "rules-safety-guard: file=$FILE"
  echo "VERDICT: SAFE"
  exit 0
fi

for i in "${!REGEXES[@]}"; do
  if printf '%s\n' "$TEXT" | grep -Eqi -- "${REGEXES[i]}"; then
    echo "rules-safety-guard: file=$FILE"
    echo "VERDICT: REJECTED"
    echo "  - ${LABELS[i]}: matched \"${PHRASES[i]}\""
    exit 1
  fi
done

echo "rules-safety-guard: file=$FILE"
echo "VERDICT: SAFE"
exit 0
