#!/usr/bin/env bash
# Deterministic structural measurement of a repository — the Tier 0 half of the
# futures ledger (ROADMAP.md Phase 5).
#
# WHAT THIS IS FOR. Every other gate in Sparkle asks "does it work?" — tests green,
# build/lint, commit-guard, code review, phase gates, E2E. None asks "what did
# shipping this cost the structure?" That is Kent Beck's features-vs-futures split,
# and this script measures the futures half so a series of measurements can exist.
#
# WHAT IT IS NOT. It is not a gate and has no pass/fail: it always exits 0 when it
# can measure, because structural drift is not a defect in the commit that carries
# it. It also does not classify a change as good or bad — it reports numbers, and
# scripts/futures-ledger.sh decides whether a trend has crossed a leverage
# threshold. A single reading here is noise; the value is in the series.
#
# WHY REPO-WIDE, NOT PER-DIFF. A per-branch scan is a unit test for structure: it
# sees only its own diff. But structure damage accumulates ACROSS branches and is
# invisible to every individual scan — a file growing 40 lines per PR for ten PRs
# never trips a size threshold on any single one. So the measurements below are
# repo-wide snapshots, comparable across close-outs, and the task's own touched files
# are reported separately as HOTSPOTS so "the same file keeps appearing" is
# answerable later.
#
# Usage:
#   structure-scan.sh <repo> [--touched <ref-range>] [--source-line-limit N]
#   structure-scan.sh <repo> --per-file <ref> [--source-line-limit N] [--] <path>...
#     <repo>                 repo to measure (must be a git worktree)
#     --touched <range>      git range (e.g. origin/main..HEAD) whose changed files
#                            are reported as HOTSPOTS. Omit for a snapshot only.
#
# LARGE_LIST and HOTSPOTS are space-separated, so a path in them is percent-encoded
# (`src/my file.py` is `src/my%20file.py`; see enc below).
#     --source-line-limit N  the "large file" line threshold (default 500)
#     --per-file <ref>       measure only the <path>s given (relative to <repo>), each at
#                            <ref> and in the working tree, and count the ones the change
#                            made worse: see PER-FILE MODE below
#
# Only tracked files are measured (`git ls-files`), so vendored trees, build output
# and anything gitignored are excluded by construction rather than by a pattern list
# that would need maintaining per ecosystem.
#
# Output is KEY=VALUE lines on stdout, one per line, stable key order. Exit 0 = a
# measurement was produced, 2 = usage/error. There is no exit 1: nothing here fails.
#
# PER-FILE MODE (docs/quality-programme-design.md § 33). scripts/quality-evidence.sh runs it on
# a phase's changed files, with <ref> = HEAD, for readability-complexity's evidence line. A
# source file that is not a test (the same is_source and is_test as below) and still exists is
# measured twice, at <ref> (0 lines and 0 imports when it is new) and on disk. It COUNTS when
# the change pushed it over a limit, or it was already over and the change made it bigger:
# lines against --source-line-limit, imports against IMPORT_LIMIT, each on its own; a file
# counts once even when both say so. A file it does not measure (deleted, a test, not source)
# counts toward nothing. Output, in this order:
#   SOURCE_LINE_LIMIT=<n>  IMPORT_LIMIT=<n>  FILES_MEASURED=<n>  COUNTED_FILES=<n>
#   FILE=<enc path> lines:<at ref>-><now> imports:<at ref>-><now> counts:<lines|imports|lines,imports|->
# one FILE line per measured file, in the order given. Exit 0 = nothing counts, 1 = at least one
# file counts (a reading, not a gate: the caller checks this against COUNTED_FILES), 2 =
# usage/error, including a <ref> that does not resolve or a file that cannot be read.

set -o pipefail

REPO=""; TOUCHED=""; LIMIT=500; PER_FILE=""; PATHS=()
# The import fan-out limit: a file importing more than this is over. The one place it is set;
# the per-file mode counts against it and the health score's import penalty starts above it.
IMPORT_LIMIT=15
while [ $# -gt 0 ]; do
  case "$1" in
    --touched)
      case "${2:-}" in
        ""|-*) echo "structure-scan: --touched requires a git range" >&2; exit 2 ;;
      esac
      TOUCHED="$2"; shift ;;
    --per-file)
      case "${2:-}" in
        ""|-*) echo "structure-scan: --per-file requires a git ref" >&2; exit 2 ;;
      esac
      PER_FILE="$2"; shift ;;
    --)
      shift
      if [ -z "$REPO" ] && [ $# -gt 0 ]; then REPO="$1"; shift; fi
      while [ $# -gt 0 ]; do PATHS+=("$1"); shift; done
      break ;;
    --source-line-limit)
      case "${2:-}" in
        ''|*[!0-9]*) echo "structure-scan: --source-line-limit requires a number" >&2; exit 2 ;;
      esac
      # Forced base 10, not a plain assignment: LIMIT is later used unquoted
      # inside a bash arithmetic context, and bash's arithmetic evaluator
      # reads a leading-zero numeral as OCTAL. `--source-line-limit 050`
      # silently measured the "huge" threshold against decimal 40, not the 50
      # the caller wrote (bug hunt 2026-09-26, BUG-50) -- the all-digits
      # validator above accepts a leading zero, so the value has to be
      # normalized to decimal here rather than rejected there.
      LIMIT=$((10#$2)); shift ;;
    -*) echo "structure-scan: unknown flag $1" >&2; exit 2 ;;
    *) if [ -z "$REPO" ]; then REPO="$1"; else PATHS+=("$1"); fi ;;
  esac
  shift
done
[ -z "$REPO" ] && { echo "structure-scan: usage: structure-scan.sh <repo> [--touched <range>] [--source-line-limit N] | <repo> --per-file <ref> [--source-line-limit N] [--] <path>..." >&2; exit 2; }
if [ -z "$PER_FILE" ] && [ "${#PATHS[@]}" -gt 0 ]; then
  echo "structure-scan: unexpected extra argument: ${PATHS[0]} (only --per-file takes paths)" >&2; exit 2
fi
if [ -n "$PER_FILE" ] && [ -n "$TOUCHED" ]; then
  echo "structure-scan: --per-file and --touched are two different readings; give one" >&2; exit 2
fi
git -C "$REPO" rev-parse --git-dir >/dev/null 2>&1 || { echo "structure-scan: not a git worktree: $REPO" >&2; exit 2; }

# --- what counts as source, and what counts as a test ------------------------------
#
# Both rules are stated here rather than inferred, because a measurement whose
# definition drifts is not comparable across entries — and comparability is the
# entire point of a ledger.
#
# NOTE on test classification: scripts/commit-guard.sh deliberately does NOT classify
# files by type, because that classification was being used as a GATE (the removed C2
# check) and a gate that misfires on a naming convention is worse than no gate. Here
# the same classification is advisory measurement, never a pass/fail, so the trade is
# different: a misclassified file skews a ratio by a little, and blocks nothing.
is_source() {
  case "$1" in
    *.ts|*.tsx|*.js|*.jsx|*.mjs|*.cjs|*.py|*.go|*.rs|*.java|*.kt|*.rb|*.php|*.cs\
    |*.swift|*.scala|*.clj|*.ex|*.exs|*.erl|*.c|*.cc|*.cpp|*.h|*.hpp|*.m|*.sh|*.bash) return 0 ;;
  esac
  return 1
}

is_test() {
  case "$1" in
    */test/*|*/tests/*|*/spec/*|*/specs/*|*/__tests__/*|test/*|tests/*|spec/*) return 0 ;;
    *_test.*|*_spec.*|*.test.*|*.spec.*|test_*.py|*Test.java|*Tests.cs|*Spec.scala) return 0 ;;
  esac
  return 1
}

# An import line, across the ecosystems Sparkle's own c4 walker already covers. This
# is an approximation on purpose: an exact per-language parser is not worth its weight
# for a number whose job is to say "this file reaches into a lot of places, and is
# reaching into more than it used to".
IMPORT_RE='^[[:space:]]*(import[[:space:]]|from[[:space:]].*[[:space:]]import[[:space:]]|#include[[:space:]]|use[[:space:]]|using[[:space:]]|require[[:space:]]*\(|const[[:space:]].*=[[:space:]]*require[[:space:]]*\()'

SCAN_TMP=$(mktemp -d "${TMPDIR:-/tmp}/structure-scan.XXXXXX") || { echo "structure-scan: cannot create a temp dir" >&2; exit 2; }
trap 'rm -rf "$SCAN_TMP"' EXIT

# enc <path> — the path as one space-free token for the space-joined LARGE_LIST and HOTSPOTS:
# `%` `space` `|` TAB and newline written %25 %20 %7C %09 %0A. Joined as-is, `src/my file.py`
# came back from the ledger as two files, `src/my` and `file.py` (bug hunt 2026-11-06,
# BUG-209); `|` would split the ledger's row. scripts/futures-ledger.sh decodes a name it prints.
enc() {
  local s="$1"
  s=${s//\%/%25}; s=${s// /%20}; s=${s//|/%7C}; s=${s//$'\t'/%09}; s=${s//$'\n'/%0A}
  printf '%s' "$s"
}

# Every source file is measured in ONE awk pass (batched by xargs), not with a
# `wc`, a `tr` and two `grep`s each — four processes per file made a 3,000-file
# repository take ~23s at every close-out. The awk reads each file with RS set to
# a control character that source text does not contain, so a file is (almost
# always) one record and its line count is the number of newlines in it: exactly
# `wc -l`, including a last line with no trailing newline, which awk's own NR
# would count one higher. Import and TODO lines are counted from the same read,
# matched with the same EREs the greps used (passed through ENVIRON, so awk
# applies no escape processing to them). Results come back one line per file in
# argument order, so no filename is ever parsed out of the output.
MEASURE='
  BEGIN {
    RS = "\001"
    for (a = 1; a < ARGC; a++) {
      f = ARGV[a]; nl = 0; imp = 0; todo = 0; part = ""; ok = 0
      while ((r = (getline rec < f)) > 0) {
        if (!ok) ok = 1
        nl += gsub(/\n/, "&", rec)
        n = split(rec, L, "\n")
        # A record boundary inside a line (the separator character itself in
        # the file) re-joins the halves, separator included, before matching.
        if (ok > 1) L[1] = part "\001" L[1]
        ok++
        for (i = 1; i < n; i++) {
          if (L[i] ~ ENVIRON["IMPORT_RE"]) imp++
          if (L[i] ~ /(TODO|FIXME|HACK|XXX)/) todo++
        }
        part = L[n]
      }
      if (part != "") {
        if (part ~ ENVIRON["IMPORT_RE"]) imp++
        if (part ~ /(TODO|FIXME|HACK|XXX)/) todo++
      }
      close(f)
      if (r < 0 && !ok) print "-"; else print nl, imp, todo
    }
    exit
  }'
# measure_files <path>... — one `lines imports todos` line per path, in order, `-` for a file
# it could not read. A relative path is read from <repo>. Both modes measure through it.
measure_files() {
  (cd "$REPO" && printf '%s\0' "$@" | IMPORT_RE="$IMPORT_RE" LC_ALL=C xargs -0 awk "$MEASURE" 2>/dev/null)
}

# --- per-file mode: only the paths given, at <ref> and now ----------------------------
if [ -n "$PER_FILE" ]; then
  # A commit id, not the name: Git Bash rewrites `<name>:<path>` when the name holds a slash.
  base=$(git -C "$REPO" rev-parse -q --verify "$PER_FILE^{commit}" 2>/dev/null) || {
    echo "structure-scan: cannot resolve $PER_FILE in $REPO" >&2; exit 2; }
  PF=(); BEFORE=(); i=0
  for f in ${PATHS[@]+"${PATHS[@]}"}; do
    [ -n "$f" ] || continue
    is_source "$f" || continue
    is_test "$f" && continue          # size and imports are production-code questions
    [ -f "$REPO/$f" ] || continue          # deleted since <ref>: nothing to measure
    i=$((i + 1))
    # New since <ref>: an empty file, so it measures 0 lines and 0 imports there.
    if git -C "$REPO" cat-file -e "$base:$f" 2>/dev/null; then
      git -C "$REPO" cat-file blob "$base:$f" > "$SCAN_TMP/before.$i" 2>/dev/null || {
        echo "structure-scan: cannot read $f at $PER_FILE" >&2; exit 2; }
    else
      : > "$SCAN_TMP/before.$i"
    fi
    PF+=("$f"); BEFORE+=("$SCAN_TMP/before.$i")
  done
  NOW=(); WAS=()
  if [ "${#PF[@]}" -gt 0 ]; then
    while IFS= read -r mline; do NOW+=("$mline"); done < <(measure_files "${PF[@]}")
    while IFS= read -r mline; do WAS+=("$mline"); done < <(measure_files "${BEFORE[@]}")
  fi
  counted=0; file_lines=""
  for idx in "${!PF[@]}"; do
    f="${PF[idx]}"
    now="${NOW[idx]:--}" was="${WAS[idx]:--}"
    if [ "$now" = "-" ] || [ "$was" = "-" ]; then echo "structure-scan: cannot read $f" >&2; exit 2; fi
    read -r n_now i_now _ <<< "$now"
    read -r n_was i_was _ <<< "$was"
    why=""
    # Over is above the limit, as LARGE_FILES counts it. A file counts when the change took it
    # over, or it was over already and the change made it bigger; touched and not grown does not.
    # Taking it over always makes it bigger, so both cases are: over now, and bigger than before.
    if [ "$n_now" -gt "$LIMIT" ] && [ "$n_now" -gt "$n_was" ]; then why="lines"; fi
    if [ "$i_now" -gt "$IMPORT_LIMIT" ] && [ "$i_now" -gt "$i_was" ]; then why="${why:+$why,}imports"; fi
    [ -n "$why" ] && counted=$((counted + 1))
    file_lines="${file_lines}FILE=$(enc "$f") lines:$n_was->$n_now imports:$i_was->$i_now counts:${why:--}"$'\n'
  done
  echo "SOURCE_LINE_LIMIT=$LIMIT"
  echo "IMPORT_LIMIT=$IMPORT_LIMIT"
  echo "FILES_MEASURED=${#PF[@]}"
  echo "COUNTED_FILES=$counted"
  printf '%s' "$file_lines"
  [ "$counted" -eq 0 ] || exit 1
  exit 0
fi

# `-z`, and a temp file rather than a variable. git C-QUOTES any path carrying a non-ASCII
# byte — café.py comes back as the literal string "caf\303\251.py", the surrounding double
# quotes included. That string then failed `[ -f "$REPO/$f" ]` and was skipped, so the file
# counted toward NOTHING: not SOURCE_FILES, not SOURCE_LINES, not LARGE_FILES, not
# MAX_LINES, not TODO_MARKERS. A ledger whose numbers are quietly wrong is worse than no
# ledger, because the whole value is that the series is comparable. `-z` emits raw
# NUL-terminated names, which also survives a path containing a newline (legal on POSIX);
# `core.quotepath=false` alone fixes the first and not the second, so it is belt-and-braces
# here, not the fix. The lists go to files because bash's $(...) discards NUL bytes
# outright, and the loops below must run in THIS shell to keep their counters.
git -C "$REPO" -c core.quotepath=false ls-files -z > "$SCAN_TMP/files" || { echo "structure-scan: cannot list files in $REPO" >&2; exit 2; }

source_files=0; source_lines=0
test_files=0; test_lines=0
large_files=0; huge_files=0
max_lines=0; max_lines_file=""
max_imports=0; max_imports_file=""
large_list=""
todo_count=0

SRC=()
while IFS= read -r -d '' f; do
  [ -z "$f" ] && continue
  is_source "$f" || continue
  [ -f "$REPO/$f" ] || continue          # a tracked-but-deleted path in a dirty tree
  SRC+=("$f")
done < "$SCAN_TMP/files"

MEASURED=()
if [ "${#SRC[@]}" -gt 0 ]; then
  # A read loop, not mapfile: this script runs under macOS's bash 3.2.
  while IFS= read -r mline; do MEASURED+=("$mline"); done < <(measure_files "${SRC[@]}")
fi

for idx in "${!SRC[@]}"; do
  f="${SRC[idx]}"
  m="${MEASURED[idx]:--}"
  [ "$m" = "-" ] && continue             # unreadable: counted toward nothing, as before
  read -r n imp t <<< "$m"

  if is_test "$f"; then
    test_files=$((test_files + 1)); test_lines=$((test_lines + n))
  else
    source_files=$((source_files + 1)); source_lines=$((source_lines + n))
    # Size and imports are production-code questions. A 2,000-line table-driven test
    # file is not the structural problem a 2,000-line service class is.
    if [ "$n" -gt "$LIMIT" ]; then
      large_files=$((large_files + 1))
      large_list="$large_list $(enc "$f"):$n"
    fi
    # `huge` is "roughly twice the limit", kept PROPORTIONAL so it cannot
    # invert. The old `LIMIT * 2 - 100` is affine: the -100 softens the boundary
    # correctly at the default 500 (900 lines) but is nonsense anywhere else, and
    # at the documented `--source-line-limit 50` the threshold went to 0 — so
    # every source file counted as huge, including files not even over the
    # `large` limit, which is a contradiction in terms, and the health score
    # dropped purely from the flag (BUG-28, ROADMAP.md Phase 54).
    #
    # 1.8x reproduces the default's 900 exactly, so the softening is preserved
    # rather than deleted. Rounded UP so that at LIMIT=1 the threshold does not
    # fall to the `large` boundary itself; `huge` is a strict subset of `large`
    # at every limit now, which is the invariant the repro pins.
    [ "$n" -ge $(( (LIMIT * 9 + 4) / 5 )) ] && huge_files=$((huge_files + 1))
    if [ "$n" -gt "$max_lines" ]; then max_lines=$n; max_lines_file="$f"; fi

    if [ "$imp" -gt "$max_imports" ]; then max_imports=$imp; max_imports_file="$f"; fi
  fi
  todo_count=$((todo_count + t))
done

# test:source as a percentage of test LINES to production LINES, integer, so the
# ledger stays greppable and diffable without a float dependency.
if [ "$source_lines" -gt 0 ]; then
  test_ratio_pct=$(( test_lines * 100 / source_lines ))
else
  test_ratio_pct=0
fi

# --- health score -------------------------------------------------------------------
#
# A headline over the components, NOT a replacement for them: a composite that only
# ever moves down cannot tell you WHICH dimension is drifting, and knowing which lever
# to pull is the whole value. Every term is printed as its own key above, and the
# formula is stated here so a score is reproducible from the components alone.
#
#   100
#   − 2 per file over the line limit                    (capped at 20)
#   − 3 per file at roughly twice the limit             (capped at 15)
#   − 1 per import above IMPORT_LIMIT (15) on the worst file (capped at 15)
#   − 1 per 2 percentage points of test:source below 50 (capped at 20)
#   − 1 per 10 TODO/FIXME/HACK/XXX markers              (capped at 10)
cap() { [ "$1" -gt "$2" ] && echo "$2" || echo "$1"; }
p_large=$(cap $((large_files * 2)) 20)
p_huge=$(cap $((huge_files * 3)) 15)
p_imports=0
[ "$max_imports" -gt "$IMPORT_LIMIT" ] && p_imports=$(cap $((max_imports - IMPORT_LIMIT)) 15)
p_tests=0
[ "$test_ratio_pct" -lt 50 ] && p_tests=$(cap $(( (50 - test_ratio_pct) / 2 )) 20)
p_todo=$(cap $((todo_count / 10)) 10)
health=$((100 - p_large - p_huge - p_imports - p_tests - p_todo))
[ "$health" -lt 0 ] && health=0

# --- hotspots: the files THIS task touched -------------------------------------------
# Recorded so a later reading can ask "has the same file shown up in K consecutive
# entries?" — the cross-branch question no single diff can answer.
hotspots=""
if [ -n "$TOUCHED" ]; then
  # Same C-quoting trap as the ls-files read above, and the same fix. Here the quoted name
  # ends in a double quote rather than an extension, so it failed is_source()'s `case` and
  # every non-ASCII file a task touched went missing from HOTSPOTS — the one field the
  # ledger exists to make comparable across entries.
  git -C "$REPO" -c core.quotepath=false diff --name-only -z "$TOUCHED" > "$SCAN_TMP/touched" 2>/dev/null || {
    echo "structure-scan: cannot read range $TOUCHED in $REPO" >&2; exit 2; }
  while IFS= read -r -d '' f; do
    [ -z "$f" ] && continue
    is_source "$f" || continue
    is_test "$f" && continue
    hotspots="$hotspots $(enc "$f")"
  done < "$SCAN_TMP/touched"
fi

# Deliberately stable key order — a ledger consumer greps by key, and a diff of two
# scans should show only the numbers that moved.
echo "SCAN_DATE=$(date -u +%Y-%m-%d)"
echo "SOURCE_LINE_LIMIT=$LIMIT"
echo "SOURCE_FILES=$source_files"
echo "SOURCE_LINES=$source_lines"
echo "TEST_FILES=$test_files"
echo "TEST_LINES=$test_lines"
echo "TEST_RATIO_PCT=$test_ratio_pct"
echo "LARGE_FILES=$large_files"
echo "HUGE_FILES=$huge_files"
echo "MAX_LINES=$max_lines"
echo "MAX_LINES_FILE=$max_lines_file"
echo "MAX_IMPORTS=$max_imports"
echo "MAX_IMPORTS_FILE=$max_imports_file"
echo "TODO_MARKERS=$todo_count"
echo "HEALTH=$health"
echo "PENALTIES=large:$p_large huge:$p_huge imports:$p_imports tests:$p_tests todo:$p_todo"
echo "LARGE_LIST=${large_list# }"
echo "HOTSPOTS=${hotspots# }"
exit 0
