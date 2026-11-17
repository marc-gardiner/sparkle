# shellcheck shell=bash
# The lens block: how a lens's text travels into the standards agent's prompt, and how that
# is proven (docs/quality-programme-design.md § The lenses are pasted). Sourced by scripts/quality-lenses.sh
# (--inject prints the blocks), hooks/dispatch-fill.sh (puts them in place of a fill line, below),
# hooks/dispatch-record.sh (re-hashes what was sent),
# scripts/commit-guard.sh's `lenses-delivered` check and scripts/quality-evidence.sh (compare with the file on disk), and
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
# <git common dir>/sparkle-reports/<slug>/<id>.md with it (docs/quality-programme-design.md § The standards report check).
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
# file's first two lines are the agent and the slug. commit-guard's `workers-dispatched` check and
# scripts/standards-report-check.sh's `readable` check name such a launch in their failure; it never passes a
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

# reads_from_transcript <transcript file> -- the files a subagent opened with its Read tool, one
# path per line, as the tool call spelled it. hooks/dispatch-record.sh runs it when the standards
# agent stops, on the agent's own transcript (SubagentStop's `agent_transcript_path`,
# https://code.claude.com/docs/en/hooks#subagentstop), and scripts/standards-report-check.sh's `reads` check
# compares the paths with the phase's files. A Read counts when its tool call has a result that is
# not an error: a call that failed (a file that does not exist) opened nothing. Grep, Glob and
# shell commands do not count, whatever they print. A transcript line that is not JSON (a
# half-written last line) is skipped; a path with a line break is dropped, since it would read as
# two. Exit 1 when the file cannot be read or jq fails, so that no list is written.
reads_from_transcript() {
  [ -r "$1" ] || return 1
  jq -c -R 'fromjson? // empty' "$1" 2>/dev/null | jq -r -s '
    def blocks: .message.content | arrays | .[] | select(type == "object");
    ([.[] | select(.type == "user") | blocks | select(.type == "tool_result" and .is_error != true) | .tool_use_id]) as $ok
    | .[] | select(.type == "assistant") | blocks
    | select(.type == "tool_use" and .name == "Read" and (.id as $i | $ok | index($i) != null)) | .input.file_path | strings
    | select(contains("\n") | not)' 2>/dev/null | tr -d '\r'
}

# reads_norm_path -- paths on stdin, one per line, in one spelling: `\` as `/`, and a drive as
# `<lower-case letter>:/` whether it came as `C:\`, `C:/` or Git Bash's `/c/`. Claude Code on
# Windows reports `C:\Users\...`, git prints `C:/Users/...`, and Git Bash `/c/Users/...`.
reads_norm_path() {
  tr -d '\r' | tr '\\' '/' | sed -E 's#^([A-Za-z]):/#\1:/#; s#^/([A-Za-z])/#\1:/#' \
    | awk '/^[A-Za-z]:/ { $0 = tolower(substr($0, 1, 1)) substr($0, 2) } { print }'
}

# THE FILL LINE (docs/quality-programme-design.md § The lenses are pasted, "The hook fills the blocks"). Instead of
# typing the loader's output into the dispatch, the session writes one line naming the loader's
# arguments, and hooks/dispatch-fill.sh runs the loader and puts its output in place of the line:
#   === FILL LENSES dir=<worktree> quality=<quality.md> task=<task file> <changed file>... ===
#   === FILL RULES dir=<worktree> task=<task file> <changed file>... ===
# The words are split on spaces and handed to the loader as separate arguments, never through a
# shell. So a line is refused when it holds any character a path here does not use: only letters,
# digits, `.`, `_`, `/`, `:`, `@`, `+`, `-` and the `=` of a key (a `\` is read as `/` first). A
# word that starts with `-` is refused, so no word can become a loader option; so are an unknown
# key, a key given twice, an empty value, and a dir that is not a directory. A path with a space
# cannot be written on the line: the session pastes the loader's output by hand instead.

# FILL_LINE_RE -- a line that is a fill line (or is trying to be one, so a malformed one is
# refused, not sent): `=== FILL LENSES` or `=== FILL RULES`, the words, `===`.
# shellcheck disable=SC2034  # read by hooks/dispatch-fill.sh, which sources this file
FILL_LINE_RE='^[[:blank:]]*=== FILL (LENSES|RULES)([[:blank:]].*)?===[[:blank:]]*$'

# fill_parse <words> <base dir> -- read a fill line's words (the text between the kind and the
# closing `===`) into FILL_DIR (resolved against <base dir> when relative), FILL_QUALITY,
# FILL_TASK and the array FILL_FILES. Exit 1 with FILL_WHY set when the line is refused.
fill_parse() {
  local s="${1//\\//}" w k v
  local -a words=()
  FILL_DIR="" FILL_QUALITY="" FILL_TASK="" FILL_WHY=""; FILL_FILES=()
  s="${s#"${s%%[![:blank:]]*}"}"; s="${s%"${s##*[![:blank:]]}"}"
  case "$s" in
    *[!A-Za-z0-9._/:@+=\ -]*) FILL_WHY="it holds a character a path here does not use (only letters, digits, . _ / : @ + - and the = of a key, words split by spaces)"; return 1 ;;
  esac
  IFS=' ' read -r -a words <<< "$s"
  for w in ${words[@]+"${words[@]}"}; do
    case "$w" in
      -*) FILL_WHY="the word '$w' starts with -"; return 1 ;;
      *=*)
        k="${w%%=*}" v="${w#*=}"
        case "$v" in "") FILL_WHY="$k= has no value"; return 1 ;; -*|*=*) FILL_WHY="the value in '$w' starts with - or holds ="; return 1 ;; esac
        case "$k" in
          dir) [ -z "$FILL_DIR" ] || { FILL_WHY="dir= is given twice"; return 1; }; FILL_DIR="$v" ;;
          quality) [ -z "$FILL_QUALITY" ] || { FILL_WHY="quality= is given twice"; return 1; }; FILL_QUALITY="$v" ;;
          task) [ -z "$FILL_TASK" ] || { FILL_WHY="task= is given twice"; return 1; }; FILL_TASK="$v" ;;
          *) FILL_WHY="'$k=' is not one of dir=, quality=, task="; return 1 ;;
        esac ;;
      *) FILL_FILES+=("$w") ;;
    esac
  done
  [ -n "$FILL_DIR" ] || { FILL_WHY="it names no dir=<worktree>"; return 1; }
  case "$FILL_DIR" in /*|[A-Za-z]:/*) ;; *) FILL_DIR="${2%/}/$FILL_DIR" ;; esac
  [ -d "$FILL_DIR" ] || { FILL_WHY="dir=$FILL_DIR is not a directory"; return 1; }
  return 0
}

# lens_fill <plugin root> -- after fill_parse, run quality-lenses.sh --inject with the line's
# arguments in its dir, and set FILL_OUT to what it printed. Exit 1 with FILL_WHY set (the
# loader's exit and last line) when the loader fails. Not run in `$(...)`, so the two survive.
# shellcheck disable=SC2034  # FILL_OUT and FILL_WHY are read by hooks/dispatch-fill.sh, which sources this file
lens_fill() {
  local err rc
  FILL_OUT=""
  err=$(mktemp "${TMPDIR:-/tmp}/lens-fill.XXXXXX") || { FILL_WHY="no temporary file"; return 1; }
  FILL_OUT=$(cd "$FILL_DIR" && bash "$1/scripts/quality-lenses.sh" --inject \
    ${FILL_QUALITY:+--quality "$FILL_QUALITY"} ${FILL_TASK:+--task "$FILL_TASK"} -- \
    ${FILL_FILES[@]+"${FILL_FILES[@]}"} 2>"$err" < /dev/null); rc=$?
  if [ "$rc" -ne 0 ]; then
    FILL_WHY="scripts/quality-lenses.sh exited $rc: $(tr -d '\r' < "$err" | tail -n 1 | cut -c1-300)"
    FILL_OUT=""; rm -f "$err"; return 1
  fi
  rm -f "$err"
  return 0
}
