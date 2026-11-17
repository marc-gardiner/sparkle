# shellcheck shell=bash
# The agent-rules index's Freshness line: how scripts/rules-index.sh stamps
# .sparkle/agent-rules-index.md with what it was built from, and how a reader proves the index is
# still what the indexer would write now without rebuilding it (ROADMAP.md Phase 56, item 56b;
# docs/quality-programme-design.md § The rules index proves itself current by hash). Sourced by scripts/rules-index.sh (writes the line, and
# --check) and scripts/agent-rules-select.sh (refuses a stale index).
#
# The line sits right under the index's `Generated:` line:
#   Freshness: rules=sha256:<64 hex> indexer=sha256:<64 hex> body=sha256:<64 hex>
#   rules    every `*.md` file under agent-rules/, the same list the indexer reads (rejected,
#            retired and frontmatter-less files included), in byte order of its path
#   indexer  the indexer's own scripts: rules-index.sh, rules-safety-guard.sh,
#            lib/rule-frontmatter.sh and this file, so a Sparkle change that would build a
#            different index makes the old one stale
#   body     the index itself, all but its first `Generated:` and first `Freshness:` lines, so a
#            hand edit to a table is caught
#
# Canonical form, so a Windows checkout (CRLF) and a Linux one hash the same: each file is framed
# as `<path> TAB <line count>`, then its lines, every CR removed and every line ending in a
# newline (a missing final newline counts as present). Only CRs and the final newline are
# forgiven: a leading blank line, a trailing space or a moved line changes the hash, because each
# could change what the indexer builds (a rule whose first line is not `---` is not indexed).

# The hash is SHA-256, the same tool scripts/lib/lens-block.sh uses (sha256sum, or shasum on
# macOS). Each hash is one awk and one hash process, called directly: a fork costs Git Bash on
# Windows far more than Linux, and this check runs on every dispatch.
if command -v sha256sum >/dev/null 2>&1; then _RULES_SUM=(sha256sum); else _RULES_SUM=(shasum -a 256); fi

_RULES_FRESH_SCRIPTS="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# The canonical form of a list of files, framed, each path with -v prefix taken off. One awk
# process however many files; exit 2 when a file cannot be read.
_RULES_CANON_AWK='BEGIN {
  for (i = 1; i < ARGC; i++) {
    f = ARGV[i]; n = 0; buf = ""
    while ((r = (getline line < f)) > 0) { gsub(/\r/, "", line); buf = buf line "\n"; n++ }
    if (r < 0) exit 2
    close(f)
    rel = f; if (index(rel, prefix) == 1) rel = substr(rel, length(prefix) + 1)
    printf "%s\t%d\n%s", rel, n, buf
  }
  exit 0
}'

# The index's own text: all but its first Generated: and first Freshness: lines, CRs removed.
_RULES_BODY_AWK='{ gsub(/\r/, "") }
  /^Generated: / && !g { g = 1; next }
  /^Freshness: / && !h { h = 1; next }
  { print }'

# _rules_hash_files <var> <prefix> <file>... -- set <var> to the hash of the files' canonical form.
_rules_hash_files() {
  local _out
  _out=$(set -o pipefail; awk -v prefix="$2" "$_RULES_CANON_AWK" "${@:3}" | "${_RULES_SUM[@]}") || return 2
  printf -v "$1" '%s' "${_out%% *}"
}

# _rules_tree_into <var> <rules-dir> -- the rules= hash: every *.md file under <rules-dir>, the
# indexer's own `find ... | LC_ALL=C sort` list. A missing or empty folder is the hash of
# nothing, not an error.
_rules_tree_into() {
  local dir="${2%/}" f files=()
  if [ -d "$dir" ]; then
    while IFS= read -r f; do [ -n "$f" ] && files+=("$f"); done <<EOF
$(find "$dir" -type f -name '*.md' | LC_ALL=C sort)
EOF
  fi
  _rules_hash_files "$1" "$dir/" ${files[@]+"${files[@]}"}
}

# _rules_indexer_into <var> -- the indexer= hash: the scripts whose change could change the index.
_rules_indexer_into() {
  local s="$_RULES_FRESH_SCRIPTS"
  _rules_hash_files "$1" "$s/" "$s/rules-index.sh" "$s/rules-safety-guard.sh" \
    "$s/lib/rule-frontmatter.sh" "$s/lib/rules-freshness.sh"
}

# _rules_body_into <var> <index> -- the body= hash.
_rules_body_into() {
  local _out
  _out=$(set -o pipefail; awk "$_RULES_BODY_AWK" "$2" | "${_RULES_SUM[@]}") || return 2
  printf -v "$1" '%s' "${_out%% *}"
}

# rules_tree_hash <rules-dir> -- print the rules= hash (exit 2 when a file cannot be read).
rules_tree_hash() { local h; _rules_tree_into h "$1" || return 2; printf '%s\n' "$h"; }

# rules_index_check <sparkle-root> -- is <sparkle-root>/agent-rules-index.md what the indexer
# would write now? 0 = current; 1 = missing or stale, with RULES_INDEX_WHY set to the reason
# (`missing`, or a sentence); 2 = a hash could not be made (a file could not be read).
# shellcheck disable=SC2034  # RULES_INDEX_WHY is read by the scripts that source this file
RULES_INDEX_WHY=""
# shellcheck disable=SC2034
rules_index_check() {
  local root="${1%/}" idx line r="" i="" b=""
  idx="$root/agent-rules-index.md"
  RULES_INDEX_WHY=""
  if [ ! -f "$idx" ]; then RULES_INDEX_WHY=missing; return 1; fi
  line=$(awk '{ gsub(/\r/, "") } /^Freshness: /' "$idx")
  if [ -z "$line" ]; then
    RULES_INDEX_WHY="it has no Freshness line, so it was written before Sparkle 19.25.0 and cannot be checked"
    return 1
  fi
  case "$line" in
    *$'\n'*) RULES_INDEX_WHY="it has more than one Freshness line"; return 1 ;;
  esac
  local re='^Freshness: rules=sha256:([0-9a-f]{64}) indexer=sha256:([0-9a-f]{64}) body=sha256:([0-9a-f]{64})$'
  if ! [[ "$line" =~ $re ]]; then
    RULES_INDEX_WHY="its Freshness line is not in the form scripts/rules-index.sh writes"
    return 1
  fi
  local want_r="${BASH_REMATCH[1]}" want_i="${BASH_REMATCH[2]}" want_b="${BASH_REMATCH[3]}"
  _rules_tree_into r "$root/agent-rules" || return 2
  if [ "$r" != "$want_r" ]; then
    RULES_INDEX_WHY="a rule file under agent-rules/ was added, removed, renamed or edited since it was built"
    return 1
  fi
  _rules_indexer_into i || return 2
  if [ "$i" != "$want_i" ]; then
    RULES_INDEX_WHY="Sparkle's indexer (scripts/rules-index.sh or a script it runs) changed since it was built"
    return 1
  fi
  _rules_body_into b "$idx" || return 2
  if [ "$b" != "$want_b" ]; then
    RULES_INDEX_WHY="its text is not what scripts/rules-index.sh wrote (it was edited by hand)"
    return 1
  fi
  return 0
}

# rules_stamp_index <built index> <rules hash> <out> -- write <out>: <built index> with the
# Freshness line put under its first Generated: line. <rules hash> is rules_tree_hash's, taken
# by the indexer before it read the rules, so a rule edited mid-run leaves the index stale rather
# than stamped current. Exit 2 when a hash cannot be made or the built index has no Generated:
# line.
rules_stamp_index() {
  local r="$2" i="" b=""
  _rules_indexer_into i || return 2
  _rules_body_into b "$1" || return 2
  awk -v line="Freshness: rules=sha256:$r indexer=sha256:$i body=sha256:$b" '
    { print } /^Generated: / && !d { print line; d = 1 }
    END { exit d ? 0 : 2 }' "$1" > "$3"
}
