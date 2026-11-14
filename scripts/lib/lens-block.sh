# shellcheck shell=bash
# The lens block: how a lens's text travels into the standards agent's prompt, and how that
# is proven (docs/quality-programme-design.md § 20). Sourced by scripts/quality-lenses.sh
# (--inject prints the blocks), hooks/dispatch-record.sh (re-hashes what was pasted),
# scripts/commit-guard.sh C7 and scripts/quality-evidence.sh (compare with the file on disk), and
# scripts/standards-report-check.sh (which lenses the dispatch carried, and its report).
#
# One block per lens:
#   === LENS <id> sha256:<64 hex> ===
#   <the lens text, canonical form>
#   === END LENS <id> ===
#
# Canonical form, so a copy that only changes line endings or trailing spaces still matches:
# CRs removed, trailing blanks removed from each line, leading and trailing blank lines dropped.
# The hash is SHA-256 of the canonical lines, each ending in a newline.

# lens_canon -- stdin to stdout, in canonical form.
lens_canon() {
  tr -d '\r' | sed 's/[[:blank:]]*$//' |
    awk 'NF { for (; b > 0; b--) print ""; print; seen = 1; next } seen { b++ }'
}

# _lens_sha256 -- the hex SHA-256 of stdin (sha256sum, or shasum on macOS).
_lens_sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum | cut -d' ' -f1
  else shasum -a 256 | cut -d' ' -f1; fi
}

# lens_hash_file <file> -- the hash of a lens file's canonical text.
lens_hash_file() { lens_canon < "$1" | _lens_sha256; }

# lens_print_block <id> <file> -- one block, for quality-lenses.sh --inject.
lens_print_block() {
  printf '=== LENS %s sha256:%s ===\n' "$1" "$(lens_hash_file "$2")"
  lens_canon < "$2"
  printf '=== END LENS %s ===\n' "$1"
}

# lens_last_standards <log> <slug> <since> -- the lens list (its `lenses=` field, found by that key
# and taken off; a report= field can sit beside it) of the LAST
# build-standards-agent dispatch the hook logged for <slug> at or after epoch <since>: the one
# whose verdict stands. A background dispatch is logged when it finishes, so this is the last to
# finish, and one still running is not read. Exit 1 when there is no such dispatch.
lens_last_standards() {
  local out
  [ -f "$1" ] || return 1
  out=$(awk -F'\t' -v s="$2" -v t="$3" \
    '$2 == "build-standards-agent" && $3 == s && $1+0 >= t+0 { seen = 1; l = ""; for (i = 5; i <= NF; i++) if (index($i, "lenses=") == 1) l = $i } END { if (seen) print "x" l }' "$1")
  [ -n "$out" ] || return 1
  out="${out#x}"
  printf '%s' "${out#lenses=}"
}

# lens_last_report <log> <slug> <since> -- the report id (its `report=` field, found by that key)
# of the same dispatch lens_last_standards reads: the LAST build-standards-agent dispatch logged
# for <slug> at or after epoch <since>. Prints nothing when that dispatch kept no report; exit 1
# when there is no such dispatch. scripts/standards-report-check.sh reads
# <git common dir>/sparkle-reports/<slug>/<id>.md with it (docs/quality-programme-design.md § 32).
lens_last_report() {
  local out
  [ -f "$1" ] || return 1
  out=$(awk -F'\t' -v s="$2" -v t="$3" \
    '$2 == "build-standards-agent" && $3 == s && $1+0 >= t+0 { seen = 1; r = ""; for (i = 5; i <= NF; i++) if (index($i, "report=") == 1) r = $i } END { if (seen) print "x" r }' "$1")
  [ -n "$out" ] || return 1
  out="${out#x}"
  printf '%s' "${out#report=}"
}

# dispatch_launched <git common dir> <agent> <slug> -- the agent ids of <agent>'s background
# launches for <slug> that hooks/dispatch-record.sh parked and no finish has claimed, one per
# line: an agent that started and has not finished, so its dispatch has no log line yet. The
# file's first two lines are the agent and the slug. commit-guard C6 and
# scripts/standards-report-check.sh SR1 name such a launch in their failure; it never passes a
# check.
dispatch_launched() {
  local f
  for f in "$1"/sparkle-launches/*.launch; do
    [ -f "$f" ] || continue
    awk -v a="$2" -v s="$3" 'NR == 1 { ok = ($0 == a) } NR == 2 { ok = ok && ($0 == s) } END { exit !(NR >= 2 && ok) }' "$f" || continue
    f="${f##*/}"; printf '%s\n' "${f%.launch}"
  done
}

# lens_record -- read a prompt on stdin, print what its lens blocks carried, comma-separated:
# <id>:<hash of the pasted text>:ok, or :altered when that hash is not the one the header
# declares. A block with no END line, or a malformed header, is not counted. Prints nothing
# when there is no block.
lens_record() {
  local dir n id declared actual out=""
  dir=$(mktemp -d "${TMPDIR:-/tmp}/lens-record.XXXXXX") || return 0
  tr -d '\r' | awk -v dir="$dir" '
    !inb && /^=== LENS [a-z0-9][a-z0-9-]* sha256:[0-9a-f]+ ===$/ {
      id = $3; dec = $4; sub(/^sha256:/, "", dec)
      n++; f = dir "/" n; printf "" > f; inb = 1; next
    }
    inb && $0 == "=== END LENS " id " ===" { close(f); print n "\t" id "\t" dec > (dir "/index"); inb = 0; next }
    inb { print > f }
  '
  if [ -f "$dir/index" ]; then
    while IFS=$'\t' read -r n id declared; do
      actual=$(lens_canon < "$dir/$n" | _lens_sha256)
      if [ "$actual" = "$declared" ]; then out="${out:+$out,}$id:$actual:ok"
      else out="${out:+$out,}$id:$actual:altered"; fi
    done < "$dir/index"
  fi
  rm -rf "$dir"
  printf '%s' "$out"
}
