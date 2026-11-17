#!/usr/bin/env bash
# Builds .sparkle/agent-rules-index.md from .sparkle/agent-rules/.
#
# Every step of this was prose in the old rules-index command, executed by a model on
# every invocation: scan the directory, parse frontmatter, count lines, classify
# auto_generated, generate the index, print a summary. All of it is mechanical, so
# all of it belongs here — the rule in docs/guiding-principles.md § Checks a script can answer run as a
# script, pointed at a build step rather than a check.
#
# Safety validation was already a script (rules-safety-guard.sh) and is invoked
# per rule; its exit code is the verdict, never re-judged here.
#
# WHAT WAS CUT, deliberately: semantic conflict detection. The old conflict-check step asked a
# model to "compare content for similar topics" across rule pairs and emit a
# Conflict Resolutions table. That table read as authoritative and was a guess —
# the determinism ladder's own test failing in the other direction, where two
# competent reviewers would NOT always agree. What replaces it is the PATTERN
# OVERLAPS section: these rules match the same token, here they are, in priority
# order. It judges nothing. The consuming agent already holds the resolution rule
# (context/agent-rules-loading.md: higher priority wins, then more specific, then
# more restrictive), so what it needed was the ordered list, not a verdict.
#
# THE FRESHNESS LINE. Under `Generated:` the index carries
#   Freshness: rules=sha256:<hex> indexer=sha256:<hex> body=sha256:<hex>
# the hash of every rule file it read, of this indexer's own scripts, and of the index's own
# text (scripts/lib/rules-freshness.sh says exactly what each covers). A reader proves the index
# is what this script would write now by recomputing them, in well under a second, instead of
# rebuilding it (docs/quality-programme-design.md § The rules index proves itself current by hash).
#
# Usage: rules-index.sh [sparkle-root]           (default: ./.sparkle)
#        rules-index.sh --check [sparkle-root]   is the index current? writes nothing
# Exit 0 = index written (rejections and warnings are recorded IN it, not failures
#          of the build), 1 = index written, but a learned rule (under _learned/)
#          declares no globs, paths or topics, so no task would ever select it: one
#          `UNMATCHED <rule>` line each. The learning step (context/learning.md) gives the
#          rule a field before it commits. A hand-written rule with none only warns.
#          2 = usage error, a missing Sparkle root, or a safety-guard
#          tooling failure — in which case no index is written, because a partial
#          index that omits an unscanned rule is worse than a stale one.
# --check: exit 0 = current (`rules-index: current — <index>`), 1 = missing or stale
#          (`rules-index: stale — <why>; run scripts/rules-index.sh`), 2 = usage error, a missing
#          Sparkle root, or a file that could not be read.

set -o pipefail

PROG=rules-index
die() { printf '%s: %s\n' "$PROG" "$1" >&2; exit 2; }

CHECK=0
if [ "${1:-}" = "--check" ]; then CHECK=1; shift; fi
case "${1:-}" in
  -*) die "unknown flag '$1' — usage: rules-index.sh [--check] [sparkle-root]" ;;
esac
[ $# -le 1 ] || die "too many arguments (got $#, expected at most 1)"

ROOT="${1:-.sparkle}"
[ -d "$ROOT" ] || die "Sparkle root not found: $ROOT (run /sparkle:ignite first)"

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd) || die "cannot resolve script directory"
SAFETY="$SCRIPT_DIR/rules-safety-guard.sh"
[ -f "$SAFETY" ] || die "rules-safety-guard.sh not found beside this script"
# shellcheck source=lib/rules-freshness.sh
. "$SCRIPT_DIR/lib/rules-freshness.sh"

RULES_DIR="$ROOT/agent-rules"
INDEX="$ROOT/agent-rules-index.md"

if [ "$CHECK" = 1 ]; then
  rules_index_check "$ROOT"
  case $? in
    0) echo "$PROG: current — $INDEX"; exit 0 ;;
    1)
      if [ "$RULES_INDEX_WHY" = missing ]; then
        echo "$PROG: stale — $INDEX is missing; run scripts/rules-index.sh"
      else
        echo "$PROG: stale — $INDEX: $RULES_INDEX_WHY; run scripts/rules-index.sh"
      fi
      exit 1 ;;
    *) die "could not hash the rule files or the index under $ROOT" ;;
  esac
fi

NOW=$(date -u +%Y-%m-%dT%H:%M:%SZ)
TMP=$(mktemp -d) || die "cannot create a temp directory"
trap 'rm -rf "$TMP"' EXIT

# ---------------------------------------------------------------------------
# Scan
# ---------------------------------------------------------------------------
if [ ! -d "$RULES_DIR" ]; then
  mkdir -p "$RULES_DIR" || die "cannot create $RULES_DIR"
  {
    printf '# Agent Rules Index\n\n'
    printf 'Generated: %s\n' "$NOW"
    printf 'Indexed: 0 rules (0 human-authored, 0 learned) | Rejected: 0 | Warnings: 0\n\n'
    printf 'No rule files yet. Add `.md` files with frontmatter to `agent-rules/`, then re-run.\n'
  } > "$TMP/index.md" || die "cannot write $INDEX"
  rules_stamp_index "$TMP/index.md" "$(rules_tree_hash "$RULES_DIR")" "$INDEX" || die "cannot hash the index or write $INDEX"
  echo "$PROG: created $RULES_DIR — add your rule files there"
  echo "$PROG: 0 rules indexed, 0 rejected, 0 warnings"
  echo "$PROG: index written to $INDEX"
  exit 0
fi

# The rules= hash is taken before the rules are read, so a rule edited mid-run leaves the
# index stale, never stamped current over text it did not read.
RULES_HASH=$(rules_tree_hash "$RULES_DIR") || die "cannot read the rule files under $RULES_DIR to hash them"
TOKENS="$TMP/tokens.tsv"      # kind \t token \t rule \t priority \t prio-value \t lines
RULES="$TMP/rules.tsv"        # rule \t display-name \t priority \t lines \t origin
REJECTS="$TMP/rejects.txt"
WARNINGS="$TMP/warnings.txt"
: > "$TOKENS"; : > "$RULES"; : > "$REJECTS"; : > "$WARNINGS"

warn() { printf '%s\n' "$1" >> "$WARNINGS"; }

# The frontmatter readers (fm_list, fm_scalar) are scripts/lib/rule-frontmatter.sh's,
# shared with scripts/learned-rules-ratio.sh.
# shellcheck source=lib/rule-frontmatter.sh
. "$SCRIPT_DIR/lib/rule-frontmatter.sh"

prio_value() {
  case "$1" in
    low) echo 100 ;; medium) echo 300 ;; high) echo 500 ;; critical) echo 900 ;;
    *) echo "" ;;
  esac
}

n_indexed=0; n_learned=0; n_human=0; n_rejected=0; n_retired=0
RETIRED="$TMP/retired.txt"; : > "$RETIRED"
UNMATCHED="$TMP/unmatched.txt"; : > "$UNMATCHED"

# Sorted so the index is byte-stable across runs and across filesystems: a
# generated file that reorders itself makes every regeneration a diff.
while IFS= read -r f; do
  [ -n "$f" ] || continue
  rel=${f#"$RULES_DIR"/}

  # Strip CR up front, same as scripts/agent-registry-guard.sh: `head -n 1`
  # does not strip a trailing CR, so a CRLF-terminated file's first line reads
  # as "---\r" and never equals the literal three-dash string — a
  # Windows-authored rule file with entirely valid frontmatter was reported
  # as having none at all (bug hunt 2026-09-26, BUG-37, same defect and same
  # fix as agent-registry-guard.sh's agent-frontmatter check). Stripping CR from the whole file
  # before any line-anchored match also keeps the closing `---` delimiter
  # correct, not just the opening one.
  content=$(tr -d '\r' < "$f")

  if [ "$(printf '%s\n' "$content" | head -n 1)" != "---" ]; then
    warn "$rel: no frontmatter — not indexed"
    continue
  fi

  # Through `bash`, never as a bare path: no script in this repo carries an exec
  # bit, and a direct call dies "Permission denied" on POSIX. Git Bash reports
  # every file on an NTFS mount as executable, so this passes locally and fails
  # only in CI — see tests/README.md on why POSIX is the side that has to be
  # assumed, not the side that gets discovered.
  bash "$SAFETY" "$f" > "$TMP/safety.out" 2>&1
  case $? in
    0) ;;
    1)
      n_rejected=$((n_rejected + 1))
      printf '%s\t%s\n' "$rel" "$(grep '^  - ' "$TMP/safety.out" | head -n 1 | sed 's/^  - //')" >> "$REJECTS"
      continue
      ;;
    *)
      cat "$TMP/safety.out" >&2
      die "rules-safety-guard.sh could not scan $rel — no index written, because an index missing an unscanned rule reads as if that rule were absent"
      ;;
  esac

  fm=$(printf '%s\n' "$content" | awk 'NR==1{next} /^---$/{exit} {print}')

  # A rule whose `superseded_by` is set is RETIRED — merged into another rule,
  # or expired (commands/close.md § Merge Overlapping Files / Expire Stale
  # Bullets: "the merged-away rule is retired, NOT deleted"). It stays on disk
  # for the audit trail and must stop loading. Indexing it anyway handed every
  # matching agent the retired rule AND the rule that absorbed it — the same
  # bullets twice, plus an "expired" rule that was meant to be gone (bug hunt
  # 2026-09-27, BUG-75).
  superseded=$(fm_scalar "$fm" superseded_by)
  if [ -n "$superseded" ] && [ "$superseded" != "null" ] && [ "$superseded" != "~" ]; then
    n_retired=$((n_retired + 1))
    printf '%s\t%s\n' "$rel" "$superseded" >> "$RETIRED"
    continue
  fi

  display=$(fm_scalar "$fm" name); [ -n "$display" ] || display="$rel"
  priority=$(fm_scalar "$fm" priority); [ -n "$priority" ] || priority=medium
  pval=$(prio_value "$priority")
  if [ -z "$pval" ]; then
    warn "$rel: priority '$priority' is not one of low|medium|high|critical — indexed as medium"
    priority=medium; pval=300
  fi
  # Lines as awk counts them: a last line with no newline is a line, so the column changes
  # only when the freshness hash does (scripts/lib/rules-freshness.sh's canonical form).
  lines=$(awk 'END { print NR }' "$f")

  if [ "$(fm_scalar "$fm" auto_generated)" = "true" ]; then
    origin=learned; n_learned=$((n_learned + 1))
  else
    origin=human; n_human=$((n_human + 1))
  fi
  n_indexed=$((n_indexed + 1))
  printf '%s\t%s\t%s\t%s\t%s\n' "$rel" "$display" "$priority" "$lines" "$origin" >> "$RULES"

  matched=0
  for kind in glob path topic; do
    case $kind in glob) key=globs ;; path) key=paths ;; topic) key=topics ;; esac
    while IFS= read -r tok; do
      [ -n "$tok" ] || continue
      matched=1
      printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$kind" "$tok" "$rel" "$priority" "$pval" "$lines" >> "$TOKENS"
    done <<EOF
$(fm_list "$fm" "$key")
EOF
  done
  if [ "$matched" -eq 0 ]; then
    # A learned rule fails here, not just warns: the learning step wrote it from a scope hint,
    # and a rule with no field is indexed and never selected, which nobody notices.
    case "$rel" in
      _learned/*) printf '%s\n' "$rel" >> "$UNMATCHED" ;;
      *) warn "$rel: declares no globs, paths or topics — indexed, but nothing will ever match it" ;;
    esac
  fi
done <<EOF
$(find "$RULES_DIR" -type f -name '*.md' | LC_ALL=C sort)
EOF

# ---------------------------------------------------------------------------
# Context load, per token. Judgment-free thresholds, unchanged from the prose:
# >500 lines ERROR, >300 WARNING, >5 rules WARNING.
# ---------------------------------------------------------------------------
LOAD="$TMP/load.tsv"          # kind \t token \t rule-count \t total-lines
LC_ALL=C sort -t"$(printf '\t')" -k1,1 -k2,2 "$TOKENS" | awk -F'\t' '
  { c[$1 "\t" $2]++; s[$1 "\t" $2] += $6 }
  END { for (k in c) print k "\t" c[k] "\t" s[k] }
' | LC_ALL=C sort > "$LOAD"

while IFS=$'\t' read -r kind tok count total; do
  [ -n "$kind" ] || continue
  if [ "$total" -gt 500 ]; then
    warn "ERROR context overload for $kind '$tok' — $count rules, $total lines"
  elif [ "$total" -gt 300 ]; then
    warn "heavy context for $kind '$tok' — $count rules, $total lines"
  fi
  [ "$count" -gt 5 ] && warn "$count rules match $kind '$tok' — consider consolidating"
done < "$LOAD"

n_unmatched=$(grep -c '' < "$UNMATCHED")
while IFS= read -r rel; do
  [ -n "$rel" ] && warn "$rel: a learned rule that declares no globs, paths or topics — nothing will ever match it; give it one"
done < "$UNMATCHED"
n_warnings=$(grep -c '' < "$WARNINGS")
max_load=$(awk -F'\t' 'BEGIN{m=0} $4>m{m=$4} END{print m+0}' "$LOAD")
if   [ "$max_load" -gt 500 ]; then load_verdict=ERROR
elif [ "$max_load" -gt 300 ]; then load_verdict=WARNING
else load_verdict=OK
fi

# ---------------------------------------------------------------------------
# Write the index
# ---------------------------------------------------------------------------
# Both orderings the index needs are sorted ONCE, up front. The tables used to
# re-sort the token file once per kind, and Pattern Overlaps re-sorted it (and
# re-scanned every row with a fresh awk) once per overlapping token — quadratic
# in the rule count for a file whose whole job is to be regenerated often.
BY_TOKEN="$TMP/by-token.tsv"; BY_PRIO="$TMP/by-prio.tsv"
LC_ALL=C sort -t"$(printf '\t')" -k2,2 -k5,5nr -k3,3 "$TOKENS" > "$BY_TOKEN"
LC_ALL=C sort -t"$(printf '\t')" -k5,5nr -k3,3 "$TOKENS" > "$BY_PRIO"

emit_token_table() {   # <kind> <first-column-header>
  local kind="$1" header="$2" any=0
  printf '| %s | Rule | Priority | Lines |\n' "$header"
  printf '|---|---|---|---|\n'
  while IFS=$'\t' read -r k tok rule priority _pval lines; do
    [ "$k" = "$kind" ] || continue
    printf '| `%s` | [%s](agent-rules/%s) | %s | %s |\n' "$tok" "$rule" "$rule" "$priority" "$lines"
    any=1
  done < "$BY_TOKEN"
  [ "$any" -eq 1 ] || printf '| _(none)_ | | | |\n'
}

{
  printf '# Agent Rules Index\n\n'
  printf '<!-- Generated by scripts/rules-index.sh. Regenerate by running it; edits here are overwritten. -->\n\n'
  printf 'Generated: %s\n' "$NOW"
  printf 'Indexed: %d rules (%d human-authored, %d learned) | Rejected: %d (unsafe) | Warnings: %d\n\n' \
    "$n_indexed" "$n_human" "$n_learned" "$n_rejected" "$n_warnings"

  printf '## Validation Summary\n\n'
  printf '### Health Check\n\n'
  printf -- '- Total rules: %d\n' "$n_indexed"
  printf -- '- Human-authored rules: %d\n' "$n_human"
  printf -- '- Learned rules (auto-generated): %d\n' "$n_learned"
  printf -- '- Heaviest single pattern: %d lines (%s)\n\n' "$max_load" "$load_verdict"

  if [ "$n_warnings" -gt 0 ]; then
    printf '### Warnings\n\n'
    sed 's/^/- /' "$WARNINGS"
    printf '\n'
  fi

  if [ "$n_retired" -gt 0 ]; then
    printf '### Retired Rules (superseded — NOT indexed)\n\n'
    printf '| Rule | Superseded by |\n|---|---|\n'
    while IFS=$'\t' read -r rule by; do
      printf '| `%s` | %s |\n' "$rule" "$by"
    done < "$RETIRED"
    printf '\n'
  fi

  if [ "$n_rejected" -gt 0 ]; then
    printf '### Rejected Rules (unsafe — NOT indexed)\n\n'
    printf '| Rule | Reason |\n|---|---|\n'
    while IFS=$'\t' read -r rule reason; do
      printf '| `%s` | %s |\n' "$rule" "$reason"
    done < "$REJECTS"
    printf '\n'
  fi

  printf -- '---\n\n## Rules by File Pattern\n\n'
  emit_token_table glob "Pattern"
  printf '\n## Rules by Path\n\n'
  emit_token_table path "Path Contains"
  printf '\n## Rules by Topic\n\n'
  emit_token_table topic "Keyword"

  printf -- '\n---\n\n## Pattern Overlaps\n\n'
  printf 'Rules that match the same token, in the order they apply — highest priority first,\n'
  printf 'then filename. This section states which rules meet and in what order; it makes no\n'
  printf 'claim about whether their content agrees. Resolve as `agent-rules-loading.md` says:\n'
  printf 'higher priority wins, then the more specific pattern, then the more restrictive\n'
  printf 'instruction.\n\n'
  # One pass: LOAD gives the tokens (in its order) and their counts, BY_PRIO the
  # rules claiming each, already highest-priority first.
  overlaps=$(awk -F'\t' '
    NR == FNR { if ($3 + 0 >= 2) { k = $1 "\t" $2; want[k] = $3; order[++n] = k }; next }
    ($1 "\t" $2) in want { k = $1 "\t" $2; list[k] = list[k] (list[k] != "" ? " → " : "") $3 " (" $4 ")" }
    END { for (i = 1; i <= n; i++) { k = order[i]; split(k, a, "\t")
            printf "- **%s `%s`** (%d rules): %s\n", a[1], a[2], want[k], list[k] } }
  ' "$LOAD" "$BY_PRIO")
  if [ -n "$overlaps" ]; then
    printf '%s\n' "$overlaps"
  else
    printf '_No token is claimed by more than one rule._\n'
  fi
} > "$TMP/index.md" || die "cannot write $INDEX"
rules_stamp_index "$TMP/index.md" "$RULES_HASH" "$INDEX" || die "cannot hash the index or write $INDEX"

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
echo "$PROG: $n_indexed rules indexed ($n_human human-authored, $n_learned learned)"
echo "$PROG: $n_rejected rejected (unsafe), $n_warnings warnings, heaviest pattern $max_load lines ($load_verdict)"
[ "$n_retired" -gt 0 ] && echo "$PROG: $n_retired retired (superseded_by set) — not indexed"
if [ "$n_rejected" -gt 0 ]; then
  while IFS=$'\t' read -r rule reason; do printf '  REJECTED %s — %s\n' "$rule" "$reason"; done < "$REJECTS"
fi
if [ "$n_warnings" -gt 0 ]; then
  sed 's/^/  WARNING /' "$WARNINGS"
fi
echo "$PROG: index written to $INDEX"
if [ "$n_unmatched" -gt 0 ]; then
  while IFS= read -r rel; do
    printf '  UNMATCHED %s — a learned rule with no globs, paths or topics; no task would select it\n' "$rel"
  done < "$UNMATCHED"
  echo "$PROG: FAIL — $n_unmatched learned rule(s) match nothing: give each a globs, paths or topics field"
  exit 1
fi
exit 0
