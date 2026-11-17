#!/usr/bin/env bash
# Which agent rules a dispatch carries (ROADMAP.md Phase 56, item 56a). The rules' counterpart of
# scripts/quality-lenses.sh: a script decides, from facts, which of the project's
# .sparkle/agent-rules/ files match the work, so no agent decides for itself and the choice can
# be checked afterwards. With --inject it also prints the rules' text in a marked block, for the
# session to paste into the dispatch; hooks/dispatch-record.sh re-hashes what was pasted.
#
# Every TDD and standards dispatch pastes its --inject output (context/build-steps/tdd.md,
# standards-check.md, context/build-steps/spec-dropped.md; docs/quality-programme-design.md § Agent rules pasted into the dispatch), and
# scripts/commit-guard.sh's rules-delivered check runs it again at the commit to check what each carried (docs/quality-programme-design.md § The rules a dispatch carried).
#
# WHAT IT READS. .sparkle/agent-rules-index.md (scripts/rules-index.sh writes it) for which
# rules exist and what each matches on, and the rule files it selects, for --inject. A rule the
# indexer retired (superseded_by) or rejected (rules-safety-guard.sh) is not in the index's
# tables, so it is never selected.
#
# A MISSING OR STALE INDEX IS REFUSED, never guessed around. Stale means the index is not what
# scripts/rules-index.sh would write now. The indexer stamps the index with a Freshness line, the
# hashes of the rule files it read, of its own scripts and of the index's text; this script
# recomputes the three (scripts/lib/rules-freshness.sh, the same check as `rules-index.sh
# --check`) and refuses on any difference or on no line at all. That catches an edited, added,
# deleted or renamed rule, a changed indexer and a hand edit to the index, and gives the same
# answer on every checkout and on CRLF and LF copies alike (file times would not). It replaced
# rebuilding the index in a temp folder, which took 4-19 seconds a call on Windows
# (docs/quality-programme-design.md § The rules index proves itself current by hash). No rule files at all is not an error: rules are
# optional, and nothing is selected.
#
# HOW A RULE MATCHES (context/agent-rules-loading.md § Identify Matching Rules, made exact):
#   glob   against each changed file, git-ignore style: a glob with no `/` is matched against
#          the file name, at any depth (`*.ts` matches src/a/b.ts); one with a `/` against the
#          whole path from the project root. `*` and `?` stop at a `/`, `**` spans folders
#          (`src/**/*.py` matches src/a.py), `{a,b}` is either, `[...]` a character class.
#          Case-sensitive.
#   path   a changed file is the path or lies under it, matched at a folder boundary: `src/auth/`
#          matches src/auth/login.ts and pkg/src/auth/x.ts, never src/oauth/x.ts; `src/auth`
#          matches src/auth/x.ts, never src/auth.ts.
#   topic  the topic appears as whole words, ignoring case, in the task's description: its
#          `# ` title line and its `## Task Description` section. `auth` matches "src/auth/" and
#          "Auth fix", never "author". The rest of the task file (the spec, the plan) is not read:
#          it names too much to say what the task is about.
# Changed files are paths from the project root; a leading `./` and Windows `\` are normalised.
#
# Usage:
#   agent-rules-select.sh [--inject] [--root <project root>] [--task <task file>] [<changed file>...]
#       --root defaults to the current directory. The changed files are the same list
#       scripts/quality-lenses.sh is given. With no --task no topic can match, and stderr says so.
#
# Output, one line per selected rule, TAB-separated, highest priority first (critical, high,
# medium, low), then by path, so the same input always gives the same output:
#   <rule path> <TAB> <priority> <TAB> <matches>
# <matches> is every `glob:<token>`, `path:<token>` and `topic:<token>` that matched, joined by
# `; `, globs first. A rule is listed once however many ways it matched.
#
# --inject: after those lines, the rules block (scripts/lib/rules-block.sh): one
# `=== RULE <rule> sha256:<hash> ===` block per selected rule, in the same order, inside
# `=== RULES <n> ===` ... `=== END RULES ===`. Nothing selected prints the empty block. A
# selected rule whose path holds anything but letters, digits, `.`, `_`, `/` and `-` is refused
# (exit 2), because the dispatch record could not carry its name: rename the file.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = listed (zero or more rules), 1 = the index is missing or stale (nothing listed,
# no block), 2 = usage error, or the selection could not be made.

set -uo pipefail

PROG=agent-rules-select
die() { printf '%s: %s\n' "$PROG" "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/rules-block.sh
. "$SCRIPT_DIR/lib/rules-block.sh"
# shellcheck source=lib/rules-freshness.sh
. "$SCRIPT_DIR/lib/rules-freshness.sh"

INJECT=0
ROOT=.
TASK=""
FILES=()
while [ $# -gt 0 ]; do
  case "$1" in
    --root)
      [ $# -ge 2 ] && [ -n "$2" ] || die "--root takes the project's root folder"
      ROOT="$2"; shift 2 ;;
    --task)
      [ $# -ge 2 ] && [ -n "$2" ] || die "--task takes the path to the task file"
      TASK="$2"; shift 2 ;;
    --inject) INJECT=1; shift ;;
    --) shift; FILES+=("$@"); break ;;
    -*) die "unknown argument '$1' — this selector takes --inject, --root <dir>, --task <file> and changed files, and has no override flags" ;;
    *) FILES+=("$1"); shift ;;
  esac
done

SPARKLE="$ROOT/.sparkle"
RULES_DIR="$SPARKLE/agent-rules"
INDEX="$SPARKLE/agent-rules-index.md"
[ -d "$SPARKLE" ] || die "no .sparkle folder under '$ROOT' (run /sparkle:ignite first, or pass --root)"
if [ -n "$TASK" ] && [ ! -f "$TASK" ]; then die "task file not found: $TASK"; fi

# empty_result -- nothing selected: no lines, and with --inject the empty block.
empty_result() { [ "$INJECT" = 1 ] && rules_print_block "$RULES_DIR"; exit 0; }

# The topic text: the task's title line and its Task Description section, one line, lower case.
TOPIC_TEXT=""
if [ -n "$TASK" ]; then
  TOPIC_TEXT=$(tr -d '\r' < "$TASK" | awk '
    /^# / && !title { title = 1; print substr($0, 3); next }
    /^## / { desc = ($0 ~ /^## Task Description[[:space:]]*$/); next }
    desc { print }' | tr '[:upper:]' '[:lower:]' | tr '\n\t' '  ')
  [ -n "${TOPIC_TEXT//[[:space:]]/}" ] || die "the task file $TASK has no description to match topics against: no '# ' title line and no '## Task Description' section"
else
  printf '%s: no --task given, so no topic rule can match\n' "$PROG" >&2
fi

# --- the index: present and current ----------------------------------------------------------
if [ ! -d "$RULES_DIR" ] || [ -z "$(find "$RULES_DIR" -type f -name '*.md' 2>/dev/null | head -n 1)" ]; then
  empty_result
fi
rules_index_check "$SPARKLE"
case $? in
  0) ;;
  1)
    if [ "$RULES_INDEX_WHY" = missing ]; then
      printf '%s: FAIL — .sparkle/agent-rules-index.md is missing, but .sparkle/agent-rules/ holds rule files: run scripts/rules-index.sh .sparkle, then run this again\n' "$PROG" >&2
    else
      printf '%s: FAIL — .sparkle/agent-rules-index.md is stale: %s. Run scripts/rules-index.sh .sparkle, then run this again\n' "$PROG" "$RULES_INDEX_WHY" >&2
    fi
    exit 1 ;;
  *) die "could not hash the rule files or the index to check it is current" ;;
esac

TMP=$(mktemp -d "${TMPDIR:-/tmp}/rules-select.XXXXXX") || die "cannot create a temp folder"
trap 'rm -rf "$TMP"' EXIT

# --- the index's tables: kind, token, rule, priority ----------------------------------------
# A row is | `<token>` | [<rule>](agent-rules/<rule>) | <priority> | <lines> |
tr -d '\r' < "$INDEX" | awk '
  /^## Rules by File Pattern$/ { k = "glob"; next }
  /^## Rules by Path$/         { k = "path"; next }
  /^## Rules by Topic$/        { k = "topic"; next }
  /^## / || /^---$/            { k = ""; next }
  k != "" && /^\| `/ {
    rest = substr($0, 4); e = index(rest, "` | ["); if (!e) next
    tok = substr(rest, 1, e - 1); rest = substr(rest, e + 5)
    e = index(rest, "](agent-rules/"); if (!e) next
    rule = substr(rest, 1, e - 1); rest = substr(rest, e + 14)
    e = index(rest, ") | "); if (!e) next
    rest = substr(rest, e + 4); e = index(rest, " | "); if (!e) next
    print k "\t" tok "\t" rule "\t" substr(rest, 1, e - 1)
  }' > "$TMP/rows.tsv"

# The changed files, normalised: `\` to `/`, no leading `./` or `/`.
: > "$TMP/files.txt"
for f in ${FILES[@]+"${FILES[@]}"}; do
  f="${f//\\//}"
  while [ "${f#./}" != "$f" ]; do f="${f#./}"; done
  f="${f#/}"
  [ -n "$f" ] && printf '%s\n' "$f" >> "$TMP/files.txt"
done

# --- match ----------------------------------------------------------------------------------
# One line per (rule, match): <prio value> TAB <rule> TAB <priority> TAB <kind rank> TAB <kind:token>
TOPICS=" $TOPIC_TEXT " FILES_LIST="$TMP/files.txt" awk -F'\t' '
  function g2re(g,    i, c, n, out, br, j, cls) {
    out = ""; n = length(g); i = 1; br = 0
    while (i <= n) {
      c = substr(g, i, 1)
      if (c == "*") {
        if (substr(g, i + 1, 1) == "*") {
          if (substr(g, i + 2, 1) == "/") { out = out "(.*/)?"; i += 3 } else { out = out ".*"; i += 2 }
        } else { out = out "[^/]*"; i++ }
        continue
      }
      if (c == "?") { out = out "[^/]"; i++; continue }
      if (c == "{") { out = out "("; br++; i++; continue }
      if (c == "}" && br > 0) { out = out ")"; br--; i++; continue }
      if (c == "," && br > 0) { out = out "|"; i++; continue }
      if (c == "[") {
        j = index(substr(g, i + 1), "]")
        if (j > 1) {
          cls = substr(g, i + 1, j - 1); if (substr(cls, 1, 1) == "!") cls = "^" substr(cls, 2)
          out = out "[" cls "]"; i += j + 1; continue
        }
      }
      if (index("\\^$.|+()[]{}", c)) { out = out "\\" c; i++; continue }
      out = out c; i++
    }
    return "^" out "$"
  }
  function norm(s) { while (substr(s, 1, 2) == "./") s = substr(s, 3); sub(/^\//, "", s); return s }
  function base(s) { sub(/.*\//, "", s); return s }
  function wordat(text, t,    p, off, before, after) {
    off = 0
    while ((p = index(substr(text, off + 1), t)) > 0) {
      p += off
      before = substr(text, p - 1, 1); after = substr(text, p + length(t), 1)
      if (before !~ /[a-z0-9_]/ && after !~ /[a-z0-9_]/) return 1
      off = p
    }
    return 0
  }
  function rank(p) { return p == "critical" ? 900 : p == "high" ? 500 : p == "low" ? 100 : 300 }
  BEGIN { topics = ENVIRON["TOPICS"]; files = ENVIRON["FILES_LIST"]; while ((getline f < files) > 0) F[++nf] = f; close(files) }
  {
    kind = $1; tok = $2; rule = $3; prio = $4; hit = 0
    if (kind == "glob") {
      g = norm(tok); re = g2re(g)
      for (i = 1; i <= nf && !hit; i++) if ((index(g, "/") ? F[i] : base(F[i])) ~ re) hit = 1
      kr = 1
    } else if (kind == "path") {
      p = norm(tok); if (p == "") next
      if (substr(p, length(p), 1) != "/") p = p "/"
      for (i = 1; i <= nf && !hit; i++) if (index("/" F[i] "/", "/" p)) hit = 1
      kr = 2
    } else if (kind == "topic") {
      t = tolower(tok); gsub(/[[:space:]]+/, " ", t); gsub(/^ | $/, "", t)
      if (t != "" && wordat(topics, t)) hit = 1
      kr = 3
    }
    if (hit) printf "%d\t%s\t%s\t%d\t%s:%s\n", rank(prio), rule, prio, kr, kind, tok
  }' "$TMP/rows.tsv" | LC_ALL=C sort -t"$(printf '\t')" -k1,1nr -k2,2 -k4,4n -k5,5 -u > "$TMP/hits.tsv"

LIST=$(awk -F'\t' '
  $2 != cur { if (cur != "") print line; cur = $2; line = ".sparkle/agent-rules/" $2 "\t" $3 "\t" $5; next }
  { line = line "; " $5 }
  END { if (cur != "") print line }' "$TMP/hits.tsv")
[ -n "$LIST" ] || empty_result

SELECTED=()
while IFS=$'\t' read -r path _; do
  r="${path#.sparkle/agent-rules/}"
  [[ "$r" =~ $RULE_ID_RE ]] || die "rule '$r' matches, but its path holds a character the dispatch record cannot carry (only letters, digits, '.', '_', '/' and '-'): rename the file and run scripts/rules-index.sh .sparkle"
  SELECTED+=("$r")
done <<< "$LIST"

printf '%s\n' "$LIST"
[ "$INJECT" = 1 ] || exit 0
printf '\n'
rules_print_block "$RULES_DIR" "${SELECTED[@]}"
exit 0
