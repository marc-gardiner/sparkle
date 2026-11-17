#!/usr/bin/env bash
# Deterministic glossary-drift check against a project's c4-glossary.md
# (ROADMAP.md Phase 16). Follows the same pattern as scripts/taxonomy-lint.sh:
# a closed set drives an allow-list, identifiers are extractable, no model in
# the pass/fail decision.
#
# Usage:
#   glossary-lint.sh <glossary-file> <changed-file>...
#     <glossary-file>   .sparkle/c4/c4-glossary.md, or any file in that shape
#     <changed-file>... one or more files to check — source or doc, extension-
#                       agnostic (identifiers and prose terms are tokenized
#                       the same way)
#
# No glossary at that path -> SKIPPED, exit 0. "Soft — Skippable when
# missing" is still correct here (ROADMAP.md Phase 16 item 4) — a project
# that hasn't run /sparkle:c4 yet has nothing to check against. Glossary
# STALENESS (a glossary that exists but no longer reflects the source) is a
# separate concern, checked by /sparkle:doctor's glossary-staleness check against the aggregator's
# own terms_input_hash — not this script's job, so it does not re-derive it.
#
# Two finding classes, because they need opposite fixes (Phase 16 item 3):
#   RENAME     — a KNOWN non-canonical variant of an already-canonicalized
#                term (pulled from "## Canonical Terms"'s own Variants
#                columns). Fix: rename the identifier to the canonical form.
#   AMBIGUOUS  — a term inside an unratified "## Ambiguities Requiring
#                Review" cluster. Fix: ratify via
#                /sparkle:c4 --refresh-from glossary. NEVER blocks — there is
#                no canonical decision yet to enforce, and blocking on an
#                undecided cluster is exactly how a glossary gets bypassed
#                rather than respected.
#
# Bounded contexts (Phase 16 item 5, "the check most likely to be got
# wrong"): every "## Bounded Contexts" surface form and every "## Local
# Implementation Identifiers" term is read into an EXEMPT set and never
# flagged, in either direction — a term legitimately canonical in one
# component is not treated as a bad variant just because a different
# component's cluster also claims a related canonical. This is the
# conservative reading: never false-positive on a term the glossary itself
# already marked as locally legitimate.
#
# Exit 0 = clean, or AMBIGUOUS-only findings.
#      1 = at least one RENAME finding.
#      2 = usage/error.
#
# Severity policy is NOT decided here — that is the project's mode for the
# naming-glossary dimension (.sparkle/quality.md; advise unless set), read by the
# CALLER (context/lenses/naming-glossary.md), same separation
# scripts/investigation-guard.sh uses: this script states a fact (a RENAME
# finding exists or it doesn't); the caller decides whether that fact blocks.
# No override flag, per scripts/commit-guard.sh — a gate the caller can
# self-waive is not a gate.
#
# What this script deliberately does NOT do: detect a genuinely NEW domain
# term. That is an open-set classification problem with no closed allow-list
# to check against — c4-code-agent's Layer 1-4 stoplists
# (context/c4-term-extraction.md) exist precisely because filtering noise out
# of "every identifier in the codebase" needs real judgment, not a Tier 0
# script. New-term surfacing already happens earlier and elsewhere: task
# creation's NEW_TERMS_INTRODUCED: flow (commands/task.md,
# commands/spec.md) is where a human/model-in-the-
# loop decides a term is new. Flagging every identifier this script has never
# seen before would flood a review with generic non-domain names (index,
# count, temp, url, ...) and get the whole check routed around — the harm
# Phase 16 item 3 explicitly warns against.

set -uo pipefail

die() { printf 'glossary-lint: %s\n' "$1" >&2; exit 2; }

GLOSSARY="${1:-}"
case "$GLOSSARY" in
  -*) die "unknown flag '$GLOSSARY' — this gate has no override flags" ;;
  "") die "usage: glossary-lint.sh <glossary-file> <changed-file>..." ;;
esac
shift
[ $# -ge 1 ] || die "usage: glossary-lint.sh <glossary-file> <changed-file>..."

if [ ! -f "$GLOSSARY" ]; then
  echo "GLOSSARY LINT SKIPPED"
  echo "Glossary: $GLOSSARY (not found)"
  echo "RESULT: SKIPPED — no glossary yet; enforcement never applies until /sparkle:c4 builds one."
  exit 0
fi

FILES=("$@")
for f in "${FILES[@]}"; do
  [ -f "$f" ] || die "changed file not found: $f"
done

# CR stripped on the way in. Every section boundary below is an exact-line
# match ("## Canonical Terms"), so a CRLF glossary — a Windows checkout, or an
# editor that writes CRLF — matched no section at all, loaded no lookups, and
# reported every changed file CLEAN: the check disappearing rather than
# failing (bug hunt 2026-09-27, BUG-73).
mapfile -t GLINES < <(tr -d '\r' < "$GLOSSARY")
GLEN=${#GLINES[@]}

# --- word normalization ------------------------------------------------------
#
# Splits an identifier/phrase into lowercase words at snake_case, kebab-case,
# and camelCase/PascalCase boundaries (including acronym runs — "HTTPServer"
# -> "http" "server"). Used identically for glossary terms and for tokens
# pulled out of a changed file, so both sides fold to the same key.

normalize_words() {
  printf '%s' "$1" | sed -E '
    s/([a-z0-9])([A-Z])/\1 \2/g
    s/([A-Z]+)([A-Z][a-z])/\1 \2/g
    s/[_-]+/ /g
  ' | tr '[:upper:]' '[:lower:]'
}

concat_words() {
  local w out=""
  for w in $(normalize_words "$1"); do out+="$w"; done
  printf '%s' "$out"
}

# --- lookup tables built from the glossary -----------------------------------

declare -A EXEMPT          # concat key (or "w:<word>") -> 1
declare -A WHOLE_LOOKUP    # concat of the full term -> "KIND|target"
declare -A SINGLE_LOOKUP   # a single constituent word -> "KIND|target"

# add_finding_source <raw-term> <kind> <target> — registers a term as a
# lookup key unless it normalizes to nothing (pure punctuation cells, e.g. a
# table separator that slipped past the caller's own row filtering).
add_finding_source() {
  local raw="$1" kind="$2" target="$3"
  local concat; concat=$(concat_words "$raw")
  [ -z "$concat" ] && return
  # RENAME always wins over AMBIGUOUS for the same key — a term that is both
  # a known-bad variant AND happens to sit in an unratified cluster is still,
  # first and foremost, a known-bad variant.
  if [ "$kind" = "AMBIGUOUS" ]; then
    case "${WHOLE_LOOKUP[$concat]:-}" in RENAME'|'*) return ;; esac
  fi
  WHOLE_LOOKUP["$concat"]="${kind}|${target}"
  # shellcheck disable=SC2207  # split on purpose; glossary identifiers carry no glob characters
  local words=($(normalize_words "$raw"))
  if [ "${#words[@]}" -eq 1 ]; then
    if [ "$kind" = "AMBIGUOUS" ]; then
      case "${SINGLE_LOOKUP[${words[0]}]:-}" in RENAME'|'*) return ;; esac
    fi
    SINGLE_LOOKUP["${words[0]}"]="${kind}|${target}"
  fi
}

add_exempt() {
  local raw="$1"
  local concat; concat=$(concat_words "$raw")
  [ -z "$concat" ] && return
  EXEMPT["$concat"]=1
  # shellcheck disable=SC2207  # split on purpose; glossary identifiers carry no glob characters
  local words=($(normalize_words "$raw"))
  [ "${#words[@]}" -eq 1 ] && EXEMPT["w:${words[0]}"]=1
}

# backtick_terms <text> — prints one backtick-quoted term per line, stripped.
backtick_terms() {
  grep -oE '`[^`]+`' <<< "$1" | sed -E 's/^`//; s/`$//'
}

# --- section range ------------------------------------------------------------

section_range() {  # prints "<start> <end>" (0-indexed, end exclusive)
  local heading="## $1" start=-1 end=$GLEN i
  for ((i = 0; i < GLEN; i++)); do
    if [ "$start" -eq -1 ]; then
      [ "${GLINES[i]}" = "$heading" ] && start=$i
      continue
    fi
    if [[ "${GLINES[i]}" == '## '* ]]; then end=$i; break; fi
  done
  [ "$start" -eq -1 ] && { printf '0 0'; return; }
  printf '%d %d' "$start" "$end"
}

# is_table_data_row <line> — false for header rows, separator rows (every
# cell, trimmed, is only "-" characters), and non-table lines. Same guard
# shape as agents/c4-glossary-aggregator-agent.md § Table-row parsing uses on the way in.
is_table_data_row() {
  local line="$1"
  [[ "$line" == '|'*'|'* ]] || return 1
  [[ "$line" =~ ^\|[[:space:]]*-+[[:space:]]*\| ]] && return 1
  backtick_terms "$line" | grep -q .
}

table_cell() {  # table_cell <line> <1-indexed-cell-after-leading-pipe>
  local line="$1" n="$2"
  IFS='|' read -ra CELLS <<< "$line"
  printf '%s' "${CELLS[$n]:-}"
}

# --- 1. Canonical Terms: every Variants entry that is NOT the canonical -----
# spelling itself becomes a RENAME source.

read -r cs ce < <(section_range "Canonical Terms")
for ((i = cs; i < ce; i++)); do
  line="${GLINES[i]}"
  is_table_data_row "$line" || continue
  canon_cell=$(table_cell "$line" 1)
  variants_cell=$(table_cell "$line" 2)
  canon_term=$(backtick_terms "$canon_cell" | head -1)
  [ -z "$canon_term" ] && continue
  canon_concat=$(concat_words "$canon_term")
  while IFS= read -r variant; do
    [ -z "$variant" ] && continue
    [ "$(concat_words "$variant")" = "$canon_concat" ] && continue
    add_finding_source "$variant" "RENAME" "$canon_term"
  done < <(backtick_terms "$variants_cell")
done

# --- 2. Ambiguities Requiring Review: every variant except the suggested ----
# canonical becomes an AMBIGUOUS source, scoped per USER-MANAGED block.

read -r as ae < <(section_range "Ambiguities Requiring Review")
in_block=0
slug=""
suggested_concat=""
collecting_variants=0
declare -a BLOCK_VARIANTS   # buffered until "Suggested canonical:" is known —
                            # it can appear before OR after "Variants observed:"

flush_block() {
  local v
  for v in "${BLOCK_VARIANTS[@]+"${BLOCK_VARIANTS[@]}"}"; do
    [ "$(concat_words "$v")" = "$suggested_concat" ] && continue
    add_finding_source "$v" "AMBIGUOUS" "$slug"
  done
  BLOCK_VARIANTS=()
}

for ((i = as; i < ae; i++)); do
  line="${GLINES[i]}"
  if [[ "$line" =~ ^\<!--[[:space:]]USER-MANAGED:[[:space:]]+(ambiguity-[A-Za-z0-9_-]+) ]]; then
    in_block=1; slug="${BASH_REMATCH[1]}"; suggested_concat=""; collecting_variants=0
    BLOCK_VARIANTS=()
    continue
  fi
  [ "$in_block" -eq 0 ] && continue
  if [[ "$line" == '<!-- /USER-MANAGED:'* ]]; then
    flush_block
    in_block=0; collecting_variants=0
    continue
  fi
  if [[ "$line" == 'Variants observed:'* ]]; then collecting_variants=1; continue; fi
  if [[ "$line" =~ ^Suggested[[:space:]]canonical:(.*)$ ]]; then
    collecting_variants=0
    suggested=$(backtick_terms "${BASH_REMATCH[1]}" | head -1)
    [ -n "$suggested" ] && suggested_concat=$(concat_words "$suggested")
    continue
  fi
  if [ "$collecting_variants" -eq 1 ]; then
    if [[ "$line" =~ ^[[:space:]]*-[[:space:]] ]]; then
      variant=$(backtick_terms "$line" | head -1)
      [ -n "$variant" ] && BLOCK_VARIANTS+=("$variant")
    else
      collecting_variants=0
    fi
  fi
done
[ "$in_block" -eq 1 ] && flush_block

# --- 3. Bounded Contexts + Local Implementation Identifiers: exempt --------

read -r bs be < <(section_range "Bounded Contexts")
for ((i = bs; i < be; i++)); do
  line="${GLINES[i]}"
  is_table_data_row "$line" || continue
  term=$(backtick_terms "$(table_cell "$line" 1)" | head -1)
  [ -n "$term" ] && add_exempt "$term"
done

read -r ls le < <(section_range "Local Implementation Identifiers")
for ((i = ls; i < le; i++)); do
  line="${GLINES[i]}"
  is_table_data_row "$line" || continue
  term=$(backtick_terms "$(table_cell "$line" 1)" | head -1)
  [ -n "$term" ] && add_exempt "$term"
done

# --- scan the changed files --------------------------------------------------

declare -a FINDINGS   # file \t line \t KIND \t token \t target
declare -A SEEN
rename_count=0
ambiguous_count=0

# normalize_batch — reads tokens on stdin, one per line, and prints each one's
# normalize_words form, one per line, in the same order: ONE sed and ONE tr for
# a whole file's vocabulary. The scan used to call normalize_words and
# concat_words for every token OCCURRENCE — a sed, a tr and two subshells each,
# so a 2,000-line source file cost tens of thousands of processes and the check
# took minutes on exactly the large files it most needs to read.
normalize_batch() {
  sed -E '
    s/([a-z0-9])([A-Z])/\1 \2/g
    s/([A-Z]+)([A-Z][a-z])/\1 \2/g
    s/[_-]+/ /g
  ' | tr '[:upper:]' '[:lower:]'
}

declare -A NORM          # token -> its normalize_words form, shared across files

for f in "${FILES[@]}"; do
  # Every token occurrence as "<line>:<token>". grep -n numbers the final line
  # even without a trailing newline, as the old `read || [ -n "$line" ]` did.
  mapfile -t OCC < <(grep -noE '[A-Za-z_][A-Za-z0-9_]*' "$f")
  [ "${#OCC[@]}" -gt 0 ] || continue

  # Normalize the tokens this run has not seen yet, in one pass.
  declare -A PENDING=()
  for occ in "${OCC[@]}"; do
    tok="${occ#*:}"
    [ -n "${NORM[$tok]+x}" ] || PENDING["$tok"]=1
  done
  if [ "${#PENDING[@]}" -gt 0 ]; then
    mapfile -t NEWTOK < <(printf '%s\n' "${!PENDING[@]}")
    mapfile -t NEWNORM < <(printf '%s\n' "${NEWTOK[@]}" | normalize_batch)
    for i in "${!NEWTOK[@]}"; do NORM["${NEWTOK[i]}"]="${NEWNORM[i]:-}"; done
  fi
  unset PENDING

  for occ in "${OCC[@]}"; do
    lineno="${occ%%:*}"
    tok="${occ#*:}"
    # shellcheck disable=SC2178  # a global string, not add_term's local array of the same name
    words="${NORM[$tok]}"
    concat="${words// /}"
    [ -z "$concat" ] && continue
    [ -n "${EXEMPT[$concat]:-}" ] && continue

    best="${WHOLE_LOOKUP[$concat]:-}"
    # An exempt constituent word is excluded from CANDIDACY only — it says
    # nothing about any OTHER word in the same multi-word identifier. The
    # old shape set a whole-token flag and broke out of the loop the moment
    # any one word was exempt, discarding `best` even when it came from an
    # earlier, unrelated word: `usrClient` (usr = known-bad variant of
    # User, Client = an unrelated exempt Bounded Contexts term) stopped
    # being flagged the moment `Client` was declared exempt, though nothing
    # about `Client` excuses `usr` (bug hunt 2026-09-26, BUG-47).
    # shellcheck disable=SC2128  # words is a string here; see above
    for one in $words; do
      [ -n "${EXEMPT[w:$one]:-}" ] && continue
      cand="${SINGLE_LOOKUP[$one]:-}"
      [ -z "$cand" ] && continue
      case "$cand" in
        RENAME'|'*) best="$cand" ;;
        AMBIGUOUS'|'*) [ -z "$best" ] && best="$cand" ;;
      esac
    done
    [ -z "$best" ] && continue

    dedupe="$f|$concat|$best"
    [ -n "${SEEN[$dedupe]:-}" ] && continue
    SEEN["$dedupe"]=1

    kind="${best%%|*}"
    target="${best#*|}"
    FINDINGS+=("$f"$'\t'"$lineno"$'\t'"$kind"$'\t'"$tok"$'\t'"$target")
    if [ "$kind" = "RENAME" ]; then
      rename_count=$((rename_count + 1))
    else
      ambiguous_count=$((ambiguous_count + 1))
    fi
  done
done

# --- report -------------------------------------------------------------------

total=$((rename_count + ambiguous_count))
if [ "$total" -eq 0 ]; then
  echo "GLOSSARY LINT CLEAN"
else
  echo "GLOSSARY LINT FINDINGS: $total"
fi
echo "Glossary: $GLOSSARY"
echo "Files checked: ${#FILES[@]}"

if [ "$total" -gt 0 ]; then
  echo
  echo "Findings:"
  n=0
  while IFS=$'\t' read -r ffile fline fkind ftok ftarget; do
    [ -z "$ffile" ] && continue
    n=$((n + 1))
    if [ "$fkind" = "RENAME" ]; then
      printf '  %d. %s:%s | RENAME\n' "$n" "$ffile" "$fline"
      printf '     Found:  %s\n' "$ftok"
      printf '     Rename to canonical: %s\n' "$ftarget"
    else
      printf '  %d. %s:%s | AMBIGUOUS\n' "$n" "$ffile" "$fline"
      printf '     Found:  %s\n' "$ftok"
      printf '     Part of unratified cluster: %s — ratify via /sparkle:c4 --refresh-from glossary\n' "$ftarget"
    fi
  done < <(printf '%s\n' "${FINDINGS[@]}" | sort -t$'\t' -k1,1 -k2,2n)
  echo
fi

echo "Summary:"
printf '  RENAME (known non-canonical variant): %d\n' "$rename_count"
printf '  AMBIGUOUS (unratified cluster):        %d\n' "$ambiguous_count"
echo

if [ "$rename_count" -gt 0 ]; then
  echo "RESULT: FAIL — known non-canonical variants found. Severity is the caller's decision (naming-glossary's mode in .sparkle/quality.md)."
  exit 1
fi
echo "RESULT: PASS — no known non-canonical variants (AMBIGUOUS findings, if any, never fail this check)."
exit 0
