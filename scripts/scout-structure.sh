#!/usr/bin/env bash
# Which files a Scout split will change are already strained? Scout's structure report.
#
# /sparkle:close keeps two structure readings that nothing read before a split: one row per
# closed task in .sparkle/futures-ledger.md, and a roadmap item with `status: proposed` when a
# trend crosses a threshold or a reflection names a future cost. This script hands both to Scout,
# so a task about to change a strained file can be preceded by a make-room task while the change
# is still cheap. It reads numbers already recorded and adds no telemetry path. No model decides
# anything here, and nothing here is a gate: there is no exit 1.
#
# Two modes, the same shape as scripts/scout-misses.sh:
#
#   scout-structure.sh [--root <dir>] [--ref <ref>]
#     Mode A, the report. context/scout.md § Trace adds its output to the Scout agent's prompt,
#     last. It names the files in a hotspot streak and the open proposed items that name them.
#     It prints nothing when there is nothing to report, so the prompt is then what it always
#     was. The instructions travel with the data, in the first two lines of the output.
#
#   scout-structure.sh [--root <dir>] [--ref <ref>] [--] <file>...
#     Mode B, one task's files. context/scout.md § Measure runs it per task, and § Approval copies
#     its `structure:` lines into the STRUCTURE block. A file over a limit now, or in a streak,
#     gets one line; a proposed item that names the file gets one more.
#
#     --root <dir>  the repository (default: git top level of the current directory)
#     --ref <ref>   where the ledger and the proposed items are read from, with scripts/show-at.sh
#                   (default: HEAD). Callers pass the metadata branch. The working tree is not
#                   read for either.
#
# Where each number comes from. There is no third copy of a limit:
#   - lines and imports: scripts/structure-scan.sh <root> --per-file HEAD -- <files>, on the
#     working tree of --root. The two limits are read from its SOURCE_LINE_LIMIT= and
#     IMPORT_LIMIT= lines, and a file is over a limit when it is above it, as LARGE_FILES counts.
#   - a streak: scripts/futures-ledger.sh <a copy of the ledger> check, its
#     `THRESHOLD recurring-hotspot` lines. The streak length and the count k are its own.
#   - a proposed item: a top-level .sparkle/roadmap/*.md whose frontmatter says
#     `status: proposed` and holds no `tasks:`, other than profile-gaps.md, quality-gaps.md and
#     doc-drift.md. It is a `crossing` when its body names one of futures-ledger.sh's four
#     threshold ids, else an `observation` when it has an `**Observed in**:` line (what
#     context/close/structural-observations.md writes); any other proposed item is not shown.
#     An item names a file when the file's path appears in its body as a whole path.
#
# The reading, one string in both modes: the parts that apply, joined by `; `:
#   `<n> lines (limit <S>)`  `<m> imports (limit <I>)`  `<k> close-outs running`
#
# No ledger, or a ledger with no rows, prints nothing in either mode: a project that never
# closed a task gets the prompt and the approval it gets today. With one row (the baseline)
# there is no streak yet, so mode A prints nothing; mode B still names a file over a limit.
#
# What reaches Scout's prompt. Only paths, whole numbers, the two kind words and roadmap file
# paths of the shape [A-Za-z0-9._-] are printed; no prose from a roadmap item or a close-out. A
# path holding `|` or a control character is left out, since it cannot be told apart from the
# line's fields.
#
# What it cannot see: a file the ledger never recorded (a task with no close-out yet), a limit a
# project passes to structure-scan.sh by hand, and an item that names a file another way (its
# folder, its class). It says nothing about whether a make-room task is worth its session: that
# call is Scout's, written in its reply.
#
# Exit 0 = answered, including nothing to say. 2 = usage error.

set -uo pipefail

die() { printf 'scout-structure: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LEDGER_PATH=".sparkle/futures-ledger.md"

ROOT=""; REF_ARG="HEAD"; FILES=()
while [ $# -gt 0 ]; do
  case "$1" in
    --root) [ $# -ge 2 ] || die "--root requires a directory"; ROOT="$2"; shift 2 ;;
    --ref)  [ $# -ge 2 ] || die "--ref requires a git ref"; REF_ARG="$2"; shift 2 ;;
    --)     shift; while [ $# -gt 0 ]; do FILES+=("$1"); shift; done ;;
    -*)     die "unknown argument '$1' — the flags are --root and --ref, then the files" ;;
    *)      FILES+=("$1"); shift ;;
  esac
done
if [ -z "$ROOT" ]; then
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository; pass --root"
fi
git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1 || die "not a git repository: $ROOT"
# A commit id, because Git Bash rewrites an argument like `fix/x:path` before git sees it.
REF=$(git -C "$ROOT" rev-parse --verify --quiet "$REF_ARG^{commit}" 2>/dev/null) \
  || die "not a commit in $ROOT: $REF_ARG"

# --- the ledger: nothing to say without one --------------------------------------------------

LEDGER_COPY=$(mktemp "${TMPDIR:-/tmp}/scout-structure.XXXXXX") || die "cannot create a temp file"
trap 'rm -f "$LEDGER_COPY"' EXIT
bash "$SCRIPT_DIR/show-at.sh" -C "$ROOT" "$REF" "$LEDGER_PATH" > "$LEDGER_COPY" 2>/dev/null || exit 0
# A row is a line that starts `| 2`, the same rows futures-ledger.sh reads.
ROWS=$(grep -c '^| 2' "$LEDGER_COPY" 2>/dev/null)
[ "${ROWS:-0}" -gt 0 ] || exit 0
NEWEST=$(grep '^| 2' "$LEDGER_COPY" | tail -n 1 | awk -F'|' '{ gsub(/^[ \t]+|[ \t\r]+$/, "", $2); print $2 }')

# safe_path <path> — 0 when the path can be printed as one field of a line.
safe_path() {
  case "$1" in ""|*'|'*|*[[:cntrl:]]*) return 1 ;; esac
  return 0
}

# --- streaks: futures-ledger.sh's own answer -------------------------------------------------

S_PATH=(); S_K=()
while IFS= read -r line; do
  case "$line" in "THRESHOLD recurring-hotspot | "*) ;; *) continue ;; esac
  rest=${line#THRESHOLD recurring-hotspot | }
  rest=${rest#* | }
  case "$rest" in *" was touched in "*) ;; *) continue ;; esac
  name=${rest% was touched in *}
  tail=${rest##* was touched in }
  k=${tail%% *}
  case "$k" in ""|*[!0-9]*) continue ;; esac
  safe_path "$name" || continue
  S_PATH+=("$name"); S_K+=("$k")
done < <(bash "$SCRIPT_DIR/futures-ledger.sh" "$LEDGER_COPY" check 2>/dev/null)

# --- the files this run is about ---------------------------------------------------------------

CAND=()
add_cand() {
  local c
  safe_path "$1" || return 0
  for c in ${CAND[@]+"${CAND[@]}"}; do [ "$c" = "$1" ] && return 0; done
  CAND+=("$1")
}
if [ "${#FILES[@]}" -gt 0 ]; then
  for f in "${FILES[@]}"; do add_cand "$f"; done
else
  for f in ${S_PATH[@]+"${S_PATH[@]}"}; do add_cand "$f"; done
fi
[ "${#CAND[@]}" -gt 0 ] || exit 0

# --- lines and imports: structure-scan.sh's own measure and limits ----------------------------

LINE_LIMIT=""; IMP_LIMIT=""; M_PATH=(); M_LINES=(); M_IMPS=()
# Exit 1 there means a file grew past a limit since HEAD, still a measurement; 2 is no measure,
# and then no file gets a lines or imports part.
SCAN_OUT=$(bash "$SCRIPT_DIR/structure-scan.sh" "$ROOT" --per-file HEAD -- "${CAND[@]}" 2>/dev/null)
SCAN_RC=$?
if [ "$SCAN_RC" -le 1 ]; then
  while IFS= read -r line; do
    case "$line" in
      SOURCE_LINE_LIMIT=*) LINE_LIMIT=${line#SOURCE_LINE_LIMIT=} ;;
      IMPORT_LIMIT=*)      IMP_LIMIT=${line#IMPORT_LIMIT=} ;;
      FILE=*)
        read -r fpart lpart ipart _ <<< "$line"
        p=${fpart#FILE=}
        p=${p//%20/ }; p=${p//%7C/|}; p=${p//%09/$'\t'}; p=${p//%0A/$'\n'}; p=${p//%25/%}
        M_PATH+=("$p"); M_LINES+=("${lpart##*->}"); M_IMPS+=("${ipart##*->}") ;;
    esac
  done <<< "$SCAN_OUT"
fi
case "$LINE_LIMIT" in ""|*[!0-9]*) LINE_LIMIT="" ;; esac
case "$IMP_LIMIT" in ""|*[!0-9]*) IMP_LIMIT="" ;; esac

# reading_for <path> — sets READING to the parts that apply, joined by `; `, or empty.
reading_for() {
  local i n m
  READING=""
  for i in ${M_PATH[@]+"${!M_PATH[@]}"}; do
    [ "${M_PATH[i]}" = "$1" ] || continue
    n=${M_LINES[i]}; m=${M_IMPS[i]}
    case "$n" in ""|*[!0-9]*) n="" ;; esac
    case "$m" in ""|*[!0-9]*) m="" ;; esac
    if [ -n "$LINE_LIMIT" ] && [ -n "$n" ] && [ "$n" -gt "$LINE_LIMIT" ]; then
      READING="$n lines (limit $LINE_LIMIT)"
    fi
    if [ -n "$IMP_LIMIT" ] && [ -n "$m" ] && [ "$m" -gt "$IMP_LIMIT" ]; then
      READING="${READING:+$READING; }$m imports (limit $IMP_LIMIT)"
    fi
    break
  done
  for i in ${S_PATH[@]+"${!S_PATH[@]}"}; do
    [ "${S_PATH[i]}" = "$1" ] || continue
    READING="${READING:+$READING; }${S_K[i]} close-outs running"
    break
  done
}

# --- proposed items that name a candidate ------------------------------------------------------

# ITEMS[<candidate index>] holds that candidate's item lines, newline-joined.
ITEMS=()
for i in "${!CAND[@]}"; do ITEMS[i]=""; done
CAND_LIST=$(printf '%s\n' "${CAND[@]}")

# classify — stdin: one roadmap item. Prints `<candidate number>\t<kind>` for each candidate path
# (SS_PATHS, newline-joined, numbered from 1) the item's body names, when it is a proposed
# structure item. Nothing else.
classify() {
  SS_PATHS="$CAND_LIST" awk '
    BEGIN { n = split(ENVIRON["SS_PATHS"], P, "\n") }
    { sub(/\r$/, "") }
    NR == 1 && $0 == "---" { fm = 1; next }
    fm {
      if ($0 == "---") { fm = 0; next }
      if ($0 ~ /^status:[ \t]*proposed[ \t]*$/) proposed = 1
      if ($0 ~ /^tasks:/) tasks = 1
      next
    }
    {
      body[++b] = $0
      if ($0 ~ /(^|[^a-z-])(large-file-count|file-at-leverage-size|import-count|recurring-hotspot)([^a-z-]|$)/) crossing = 1
      if (index($0, "**Observed in**:")) observed = 1
    }
    # names(p) — the path p appears in the body as a whole path, not as part of a longer one.
    function names(p,   j, line, s, at, before, after, next2) {
      for (j = 1; j <= b; j++) {
        line = body[j]; s = 1
        while ((at = index(substr(line, s), p)) > 0) {
          at += s - 1
          before = (at == 1) ? "" : substr(line, at - 1, 1)
          after = substr(line, at + length(p), 1)
          next2 = substr(line, at + length(p) + 1, 1)
          if (before !~ /[A-Za-z0-9_.\/-]/ && after !~ /[A-Za-z0-9_\/-]/ && !(after == "." && next2 ~ /[A-Za-z0-9_]/)) return 1
          s = at + 1
        }
      }
      return 0
    }
    END {
      if (!proposed || tasks) exit
      kind = crossing ? "crossing" : (observed ? "observation" : "")
      if (kind == "") exit
      for (i = 1; i <= n; i++) if (P[i] != "" && names(P[i])) printf "%d\t%s\n", i, kind
    }'
}

while IFS= read -r item; do
  case "$item" in
    .sparkle/roadmap/profile-gaps.md|.sparkle/roadmap/quality-gaps.md|.sparkle/roadmap/doc-drift.md) continue ;;
  esac
  printf '%s\n' "$item" | grep -Eq '^\.sparkle/roadmap/[A-Za-z0-9._-]+\.md$' || continue
  while IFS=$'\t' read -r num kind; do
    idx=$((num - 1))
    ITEMS[idx]="${ITEMS[idx]}item: ${CAND[idx]} | $kind | $item"$'\n'
  done < <(bash "$SCRIPT_DIR/show-at.sh" -C "$ROOT" "$REF" "$item" 2>/dev/null | classify)
done < <(git -C "$ROOT" -c core.quotepath=false ls-tree --name-only "$REF" -- .sparkle/roadmap/ 2>/dev/null)

# --- print ----------------------------------------------------------------------------------

OUT=""
for i in "${!CAND[@]}"; do
  reading_for "${CAND[i]}"
  [ -z "$READING" ] || OUT="${OUT}structure: ${CAND[i]} | $READING"$'\n'
  OUT="${OUT}${ITEMS[i]}"
done
[ -n "$OUT" ] || exit 0

if [ "${#FILES[@]}" -eq 0 ]; then
  printf 'STRUCTURE REPORT: files that close-outs have already marked as strained, from the futures ledger and the proposed roadmap items. Written by scripts/scout-structure.sh; a reading, not a gate.\n'
  printf 'When a task in your split will change one of these files, either cut a make-room task ahead of it, listed in blocked_by of the task that changes it, or say in one line why not. Your split still comes from tracing this request.\n'
  printf 'Ledger: %s reading(s), newest %s.\n' "$ROWS" "$NEWEST"
fi
printf '%s' "$OUT"
exit 0
