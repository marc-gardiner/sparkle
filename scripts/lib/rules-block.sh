# shellcheck shell=bash
# The rules block: how the agent rules a dispatch carries travel into its prompt, and how that
# is proven (ROADMAP.md Phase 56, item 56a). Sourced by scripts/agent-rules-select.sh (--inject
# prints the block), hooks/dispatch-fill.sh (puts it in place of a `=== FILL RULES` line, the fill
# line in scripts/lib/lens-block.sh) and hooks/dispatch-record.sh (re-hashes what was sent). The text form and
# the hash are scripts/lib/lens-block.sh's (lens_canon, _lens_sha256), so a rule and a lens are
# canonicalised and hashed one way.
#
# One outer block per dispatch, holding one inner block per rule, in the selector's order:
#   === RULES <n> ===
#   === RULE <rule> sha256:<64 hex> ===
#   <the rule file's text, canonical form>
#   === END RULE <rule> ===
#   === END RULES ===
# <rule> is the file's path under .sparkle/agent-rules/ (e.g. _learned/naming.md). Zero rules is
# the outer block with nothing inside it, so "carried no rules" differs from "carried no block".
#
# Unlike a lens block, the outer block has a count: an inner block can only be counted inside a
# complete outer block that holds exactly the number of rules its header declares.

# shellcheck source=lens-block.sh
. "$(dirname "${BASH_SOURCE[0]}")/lens-block.sh"

# RULE_ID_RE -- the characters a rule's name may use: it goes into a comma- and colon-separated
# log field, so a comma, colon, space, tab or newline could forge a second entry.
# shellcheck disable=SC2034  # read by scripts/agent-rules-select.sh, which sources this file
RULE_ID_RE='^[A-Za-z0-9._/-]+$'

# rules_print_block <rule-dir> <rule>... -- the outer block, with one inner block per <rule>
# (each a path under <rule-dir>).
rules_print_block() {
  local dir="$1" r; shift
  printf '=== RULES %d ===\n' "$#"
  for r in "$@"; do
    printf '=== RULE %s sha256:%s ===\n' "$r" "$(lens_hash_file "$dir/$r")"
    lens_canon < "$dir/$r"
    printf '=== END RULE %s ===\n' "$r"
  done
  printf '=== END RULES ===\n'
}

# rules_record -- read a prompt on stdin, print what its rules block carried, comma-separated:
# <rule>:<hash of the pasted text>:ok, or :altered when that hash is not the one the header
# declares; `none` for a complete block with no rules in it. Only the first complete outer block
# counts. Prints nothing when there is no complete outer block, or its count is wrong.
rules_record() {
  local dir n id declared actual out=""
  dir=$(mktemp -d "${TMPDIR:-/tmp}/rules-record.XXXXXX") || return 0
  tr -d '\r' | awk -v dir="$dir" '
    !outer && /^=== RULES [0-9]+ ===$/ { outer = 1; want = $3 + 0; n = 0; next }
    outer && !inb && $0 == "=== END RULES ===" {
      if (n == want) print n > (dir "/done")
      exit
    }
    outer && !inb && /^=== RULE [A-Za-z0-9._\/-]+ sha256:[0-9a-f]+ ===$/ {
      id = $3; dec = $4; sub(/^sha256:/, "", dec)
      n++; f = dir "/" n; printf "" > f; inb = 1; next
    }
    inb && $0 == "=== END RULE " id " ===" { close(f); print n "\t" id "\t" dec > (dir "/index"); inb = 0; next }
    inb { print > f }
  '
  if [ -f "$dir/done" ]; then
    if [ -f "$dir/index" ]; then
      while IFS=$'\t' read -r n id declared; do
        actual=$(lens_canon < "$dir/$n" | _lens_sha256)
        if [ "$actual" = "$declared" ]; then out="${out:+$out,}$id:$actual:ok"
        else out="${out:+$out,}$id:$actual:altered"; fi
      done < "$dir/index"
    else
      out=none
    fi
  fi
  rm -rf "$dir"
  printf '%s' "$out"
}

# rules_fill <plugin root> -- after fill_parse (scripts/lib/lens-block.sh) read a `=== FILL RULES`
# line, run agent-rules-select.sh --inject with its task file and files in its dir, and set
# FILL_OUT to what it printed. Exit 1 with FILL_WHY set (the selector's exit and last line) when
# the selector fails: exit 1 is an index that is missing or stale, which the session rebuilds
# before it dispatches again. A quality= word has no meaning here and is refused.
# shellcheck disable=SC2034  # FILL_OUT and FILL_WHY are read by hooks/dispatch-fill.sh, which sources this file
rules_fill() {
  local err rc
  FILL_OUT=""
  [ -z "$FILL_QUALITY" ] || { FILL_WHY="quality= belongs on the FILL LENSES line, not FILL RULES"; return 1; }
  err=$(mktemp "${TMPDIR:-/tmp}/rules-fill.XXXXXX") || { FILL_WHY="no temporary file"; return 1; }
  FILL_OUT=$(cd "$FILL_DIR" && bash "$1/scripts/agent-rules-select.sh" --inject \
    ${FILL_TASK:+--task "$FILL_TASK"} -- ${FILL_FILES[@]+"${FILL_FILES[@]}"} 2>"$err" < /dev/null); rc=$?
  if [ "$rc" -ne 0 ]; then
    FILL_WHY="scripts/agent-rules-select.sh exited $rc: $(tr -d '\r' < "$err" | tail -n 1 | cut -c1-300)"
    FILL_OUT=""; rm -f "$err"; return 1
  fi
  rm -f "$err"
  return 0
}
