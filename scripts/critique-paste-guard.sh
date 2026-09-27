#!/usr/bin/env bash
# Deterministic non-canonical-token scan for context/critique-paste-guard.md
# Step 1 ("Scan for non-canonical tokens").
#
# Pass/fail is THIS SCRIPT'S EXIT CODE — never an LLM judgment. Same contract
# as scripts/commit-guard.sh and scripts/pr-body-guard.sh.
#
# Usage:
#   critique-paste-guard.sh <text-file>
#     <text-file>   the pasted content being considered for application to a
#                   task file (save the paste to a temp file first)
#
# There is deliberately NO override/skip flag: a gate the caller can
# self-waive is not a gate.
#
# SCOPE, deliberately narrow: this script replaces only Step 1 (the scan).
# Two things stay with the model on purpose, unchanged:
#   - Activation (critique-paste-guard.md "When This Rule Activates") — WHETHER
#     the guard applies at all is a natural-language-intent question ("is the
#     user asking to apply this paste, or just discussing it?", "is this
#     already present in the target file?"). Not reducible to a text pattern;
#     the model decides this before ever invoking the script.
#   - Step 2's canonical-mapping suggestion — once a violation is found, what
#     to suggest instead is exactly the "model proposes, script verifies"
#     tier (context/model-selection-strategy.md's determinism ladder, tier 2).
#     This script reports WHAT is non-canonical, never a proposed fix.
#
# Allow-lists are read from context/canonical-taxonomy.md at run time — never
# duplicated here — so this script cannot drift from the single source of
# truth every other taxonomy consumer already reads. The reader itself lives in
# lib/taxonomy-sets.sh, shared with scripts/taxonomy-lint.sh: two copies of the
# parser is how the paste scan and the lint gate would come to disagree about
# what "canonical" means.
#
# Exit 0 = CLEAN, 1 = NON-CANONICAL TOKENS FOUND (prints each, one per line),
# 2 = usage/error.

set -uo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
TAXONOMY="${TAXONOMY:-$SCRIPT_DIR/../context/canonical-taxonomy.md}"

die() { printf 'critique-paste-guard: %s\n' "$1" >&2; exit 2; }

FILE="${1:-}"
case "$FILE" in
  -*) die "unknown flag '$FILE' — this gate has no override flags" ;;
  "") die "usage: critique-paste-guard.sh <text-file>" ;;
esac
[ -f "$FILE" ] || die "file not found: $FILE"
[ $# -le 1 ] || die "too many arguments (got $#, expected 1)"

# shellcheck source=lib/taxonomy-sets.sh
. "$SCRIPT_DIR/lib/taxonomy-sets.sh"
taxonomy_load "$TAXONOMY" "critique-paste-guard" \
  AC_PREFIXES WORK_ITEM_TYPES SPEC_HEADERS TEST_HEADERS || exit 2

in_list() { taxonomy_in_list "$@"; }

violations=()

# --- AC-* prefix check -------------------------------------------------------
while IFS= read -r tok; do
  [ -z "$tok" ] && continue
  prefix="${tok%-*}"   # AC-DATA-3 -> AC-DATA
  in_list "$prefix" AC_PREFIXES || violations+=("AC prefix: \"$tok\" ($prefix is not in taxonomy://AC_PREFIX)")
done < <(grep -oE 'AC-[A-Z0-9]+-[0-9]+' "$FILE" | sort -u)

# --- Work Item Type value check -------------------------------------------------
ft_line=$(grep -m1 -oE 'Work Item Type\*{0,2}:.*' "$FILE" || true)
if [ -n "$ft_line" ]; then
  ft_val=$(printf '%s' "$ft_line" | sed -E 's/^Work Item Type\*{0,2}:[[:space:]]*//; s/\*+$//' | taxonomy_trim_ws)
  in_list "$ft_val" WORK_ITEM_TYPES || violations+=("Work Item Type: \"$ft_val\" is not in taxonomy://WORK_ITEM_TYPE")
fi

# --- Section heading check ----------------------------------------------------
# A "## " heading may also be one of the task file's own top-level sections,
# taxonomy://TASK_SECTIONS. Those were never consulted, so "## Test Strategy" and
# "## Specification" — the canonical sections, and the very replacement
# context/critique-paste-guard.md's own worked example proposes for
# "## Tests / Validation" — were reported as non-canonical (bug hunt 2026-09-27,
# BUG-71). A "### " heading is still judged against the two sub-header sets only.
# TASK_SECTIONS is not a REQUIRED set here: a taxonomy that declares none simply
# adds nothing to what a "## " heading may be.
while IFS= read -r raw; do
  [ -z "$raw" ] && continue
  heading=$(printf '%s' "$raw" | sed -E 's/^#{2,3}[[:space:]]+//; s/[[:space:]]+$//')
  [ -z "$heading" ] && continue
  case "$raw" in
    '## '*) in_list "$heading" TASK_SECTIONS && continue ;;
  esac
  in_list "$heading" SPEC_HEADERS && continue
  in_list "$heading" TEST_HEADERS && continue
  violations+=("Heading: \"$heading\" is not in taxonomy://SPEC_SECTION_HEADERS or taxonomy://TEST_STRATEGY_HEADERS")
done < <(grep -E '^(## |### )' "$FILE" | tr -d '\r')

echo "critique-paste-guard: file=$FILE"
if [ "${#violations[@]}" -gt 0 ]; then
  echo "VERDICT: NON-CANONICAL TOKENS FOUND"
  for v in "${violations[@]}"; do
    echo "  - $v"
  done
  exit 1
fi
echo "VERDICT: CLEAN"
exit 0
