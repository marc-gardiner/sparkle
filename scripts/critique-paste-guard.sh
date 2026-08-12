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
# truth every other taxonomy consumer already reads.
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
[ -f "$TAXONOMY" ] || die "canonical-taxonomy.md not found: $TAXONOMY"

# extract_after <section-anchor> <block-marker> — lines inside the fenced
# block that follows <block-marker>, itself inside the "## `taxonomy://X`"
# section named by <section-anchor>. Anchor match is restricted to lines
# starting with "## " so the file's own frontmatter comment (which lists
# every taxonomy:// anchor as a plain "# " line, ahead of the real sections)
# can never be mistaken for the section heading.
extract_after() {
  local anchor="$1" marker="$2"
  awk -v a="$anchor" -v m="$marker" '
    !seen_anchor && $0 ~ /^## / && index($0, a) { seen_anchor=1; next }
    !seen_anchor { next }
    found && /^```/ { exit }
    found { print }
    seen_anchor && index($0, m) { found=1; next }
  ' "$TAXONOMY"
}

# trim — leading whitespace, a trailing " (...)" annotation, and trailing
# whitespace. Turns "  Invocation Method            (End-User features only)"
# into "Invocation Method".
trim() {
  sed -E 's/^[[:space:]]+//; s/[[:space:]]*\([^)]*\)[[:space:]]*$//; s/[[:space:]]+$//'
}

mapfile -t AC_PREFIXES < <(extract_after "taxonomy://AC_PREFIX" "ALLOWED PREFIXES:" \
  | grep -oE '^  AC-[A-Z]+' | sed 's/^  //')
mapfile -t FEATURE_TYPES < <(extract_after "taxonomy://FEATURE_TYPE" "ALLOWED VALUES (exact strings, case-sensitive):" \
  | grep -v '^[[:space:]]*$' | trim)
mapfile -t SPEC_HEADERS < <(extract_after "taxonomy://SPEC_SECTION_HEADERS" "ALLOWED SUB-HEADERS (exact strings):" \
  | grep -v '^[[:space:]]*$' | trim)
mapfile -t TEST_HEADERS < <(extract_after "taxonomy://TEST_STRATEGY_HEADERS" "ALLOWED SUB-HEADERS (exact strings):" \
  | grep -v '^[[:space:]]*$' | trim)

[ "${#AC_PREFIXES[@]}" -eq 0 ] && die "parsed zero AC prefixes from $TAXONOMY — taxonomy file format may have changed"

in_list() {  # in_list <needle> <haystack-array-name>
  local needle="$1" name="$2[@]" item
  for item in "${!name}"; do
    [ "$item" = "$needle" ] && return 0
  done
  return 1
}

violations=()

# --- AC-* prefix check -------------------------------------------------------
while IFS= read -r tok; do
  [ -z "$tok" ] && continue
  prefix="${tok%-*}"   # AC-DATA-3 -> AC-DATA
  in_list "$prefix" AC_PREFIXES || violations+=("AC prefix: \"$tok\" ($prefix is not in taxonomy://AC_PREFIX)")
done < <(grep -oE 'AC-[A-Z]+-[0-9]+' "$FILE" | sort -u)

# --- Feature Type value check -------------------------------------------------
ft_line=$(grep -m1 -oE 'Feature Type\*{0,2}:.*' "$FILE" || true)
if [ -n "$ft_line" ]; then
  ft_val=$(printf '%s' "$ft_line" | sed -E 's/^Feature Type\*{0,2}:[[:space:]]*//; s/\*+$//' | trim)
  in_list "$ft_val" FEATURE_TYPES || violations+=("Feature Type: \"$ft_val\" is not in taxonomy://FEATURE_TYPE")
fi

# --- Section heading check ----------------------------------------------------
while IFS= read -r heading; do
  [ -z "$heading" ] && continue
  in_list "$heading" SPEC_HEADERS && continue
  in_list "$heading" TEST_HEADERS && continue
  violations+=("Heading: \"$heading\" is not in taxonomy://SPEC_SECTION_HEADERS or taxonomy://TEST_STRATEGY_HEADERS")
done < <(grep -E '^(## |### )' "$FILE" | sed -E 's/^#{2,3}[[:space:]]+//' | sed -E 's/[[:space:]]+$//')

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
