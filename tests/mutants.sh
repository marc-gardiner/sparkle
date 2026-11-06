#!/usr/bin/env bash
# Break each check and prove its test goes red.
#
# A regression test is only evidence if it fails when the code it guards is
# broken. A table lists the breaks; for each one this tool edits a throwaway
# copy of the tree at HEAD, runs the tests that are supposed to catch it, and
# requires them to FAIL:
#
#   bash tests/mutants.sh <table> [--jobs N] [--base <ref>] [--timeout SECS] [id-filter]
#
#   --jobs N        workers running breaks at once (default 4; see JOBS below)
#   --base <ref>    the commit <REVERT> rows restore files from (default: the
#                   merge-base of HEAD and origin/main)
#   --timeout SECS  the limit for one test run (default 1200)
#   id-filter       only the breaks whose id matches this grep pattern
#
# Tables live in tests/mutants/. One edit per row, TAB-separated:
#
#   <id> TAB <file> TAB <old text> TAB <new text> TAB <filter> [TAB only:<os>]
#
# Rows sharing an id are one break, applied together. <old> is replaced at its
# first occurrence; if it is not in the file the break is INVALID, never
# "killed", so a refactor that moves a line shows up instead of quietly
# weakening the check. <new> of `<REVERT>` restores <file> from --base;
# `<EMPTY>` deletes <old> (a TAB is IFS whitespace, so an empty field cannot be
# written as nothing between two TABs). <filter> is a tests/run.sh filter, or
# `py:<test file> <pytest -k expression>`. `only:linux` (or windows, macos)
# marks a break that can only be proven on that OS: elsewhere it is skipped
# and named, not left as a permanent survivor.
#
# Verdicts. Only the first is proof:
#   killed      the test run reached its own summary and reported a failed
#               case; the first FAIL line is printed as the evidence.
#   SURVIVED    the tests passed with the break in place.
#   NO VERDICT  the run died without its summary line, matched no test, or
#               failed only through crashes the runner reported for it (a test
#               file killed from outside, for memory say, is not proof).
#   TIMEOUT     over --timeout. A break can cause an endless loop; a human
#               reads it and decides. It fails the run until then.
#   INVALID     an <old> text, or a <REVERT> file, was not found.
#   skipped     only provable on another OS (only:<os>).
#
# Exit 0 only when the unbroken copy passes every filter first (a kill proves
# nothing against a red baseline) and every break run is killed. Breaks run
# with SPARKLE_FAIL_FAST=1, so a run stops at its first red case; the baseline
# runs without it. A break that survives still costs its whole test file.
#
# Not a *.test.sh on purpose: it runs test files many times over and takes
# minutes, so it is run by hand when a check or its test changes.
#
# It copies what is COMMITTED (git archive HEAD). Commit before running it.

set -uo pipefail

# Four, not more: two runs at once were once stopped by Claude Code for low
# memory and the cause was never found. Raise it per run with --jobs.
JOBS=4
TIMEOUT=1200
BASE_ARG=""
TABLE=""
ONLY=""

# Start no new break while free memory is under this. 1 GB is a judgment call,
# not a measurement: enough headroom for one more test run on this suite.
MIN_FREE_MB="${MUTANTS_MIN_FREE_MB:-1024}"
MEMINFO="${MUTANTS_MEMINFO:-/proc/meminfo}"

die() { echo "mutants: $1" >&2; exit 2; }

while [ $# -gt 0 ]; do
  case "$1" in
    # A flag with no value is a usage error: `shift 2` with one argument left shifts nothing,
    # so the loop saw the same flag forever (bug hunt 2026-11-06, BUG-210).
    --jobs)    [ $# -ge 2 ] || die "--jobs needs a value"; JOBS="$2"; shift 2 ;;
    --base)    [ $# -ge 2 ] || die "--base needs a value"; BASE_ARG="$2"; shift 2 ;;
    --timeout) [ $# -ge 2 ] || die "--timeout needs a value"; TIMEOUT="$2"; shift 2 ;;
    -h|--help) sed -n '2,/^set -uo/p' "$0" | sed '$d; s/^# \{0,1\}//'; exit 0 ;;
    -*)        die "unknown option $1" ;;
    *)         if [ -z "$TABLE" ]; then TABLE="$1"; elif [ -z "$ONLY" ]; then ONLY="$1"; else die "too many arguments"; fi; shift ;;
  esac
done

[ -n "$TABLE" ] || die "usage: tests/mutants.sh <table> [--jobs N] [--base <ref>] [--timeout SECS] [id-filter]"
[ -f "$TABLE" ] || die "no table at $TABLE"
case "$JOBS" in ''|*[!0-9]*|0) die "--jobs needs a whole number above 0" ;; esac
case "$TIMEOUT" in ''|*[!0-9]*|0) die "--timeout needs a whole number of seconds above 0" ;; esac
command -v timeout >/dev/null 2>&1 || die "needs the 'timeout' command (coreutils)"

# The table belongs to the repo it describes: that repo is the one copied.
TABLE_DIR=$(cd "$(dirname "$TABLE")" && pwd)
TABLE_NAME=$(basename "$TABLE")
ROOT=$(git -C "$TABLE_DIR" rev-parse --show-toplevel 2>/dev/null) || die "$TABLE is not inside a git repo"
HEAD_SHA=$(git -C "$ROOT" rev-parse --verify -q 'HEAD^{commit}') || die "the repo has no commit to copy"

case "$(uname -s)" in
  Linux*) OS=linux ;;
  Darwin*) OS=macos ;;
  MINGW*|MSYS*|CYGWIN*) OS=windows ;;
  *) OS=$(uname -s | tr '[:upper:]' '[:lower:]') ;;
esac

PY="${PYTHON:-}"
if [ -z "$PY" ]; then
  for c in python3 python; do
    if "$c" -c 'import sys' >/dev/null 2>&1; then PY="$c"; break; fi
  done
fi
[ -n "$PY" ] || die "needs Python to apply edits (set PYTHON)"

# --- the table ----------------------------------------------------------------

R_ID=(); R_FILE=(); R_OLD=(); R_NEW=(); R_FILTER=(); R_ONLY=()
lineno=0
while IFS= read -r line || [ -n "$line" ]; do
  lineno=$((lineno + 1))
  line="${line%$'\r'}"
  case "$line" in '#'*|'') continue ;; esac
  [ -z "${line//[[:space:]]/}" ] && continue
  IFS=$'\t' read -r id file old new filter only extra <<<"$line"
  if [ -z "$id" ] || [ -z "$file" ] || [ -z "$old" ] || [ -z "$new" ] || [ -z "$filter" ] || [ -n "${extra:-}" ]; then
    die "$TABLE_NAME line $lineno: expected <id> <file> <old> <new> <filter> [only:<os>], TAB-separated"
  fi
  case "${only:-}" in ''|only:?*) ;; *) die "$TABLE_NAME line $lineno: the sixth field must be only:<os>, got '$only'" ;; esac
  R_ID+=("$id"); R_FILE+=("$file"); R_OLD+=("$old"); R_NEW+=("$new"); R_FILTER+=("$filter"); R_ONLY+=("${only#only:}")
done < "$TABLE"

# Breaks: one per id, in the order ids first appear.
B_ID=(); B_FILTER=(); B_ONLY=()
declare -A SEEN=()
for i in "${!R_ID[@]}"; do
  id="${R_ID[$i]}"
  if [ -n "${SEEN[$id]:-}" ]; then
    k="${SEEN[$id]}"
    [ "${B_FILTER[$k]}" = "${R_FILTER[$i]}" ] || die "$TABLE_NAME: rows of $id name different filters"
    [ -n "${R_ONLY[$i]}" ] && B_ONLY[$k]="${R_ONLY[$i]}"
    continue
  fi
  if [ -n "$ONLY" ] && ! printf '%s\n' "$id" | grep -q -- "$ONLY"; then continue; fi
  SEEN[$id]=${#B_ID[@]}
  B_ID+=("$id"); B_FILTER+=("${R_FILTER[$i]}"); B_ONLY+=("${R_ONLY[$i]}")
done
[ "${#B_ID[@]}" -gt 0 ] || die "no break in $TABLE_NAME${ONLY:+ matches '$ONLY'} — nothing run proves nothing"

# The baseline runs each filter the chosen breaks use, once.
F=()
declare -A FSEEN=()
for f in "${B_FILTER[@]}"; do
  [ -n "${FSEEN[$f]:-}" ] && continue
  FSEEN[$f]=1; F+=("$f")
done

NEEDS_BASE=0; NEEDS_PY=0
for i in "${!R_ID[@]}"; do
  [ -n "${SEEN[${R_ID[$i]}]:-}" ] || continue
  [ "${R_NEW[$i]}" = "<REVERT>" ] && NEEDS_BASE=1
  case "${R_FILTER[$i]}" in py:*) NEEDS_PY=1 ;; esac
done

BASE=""
if [ -n "$BASE_ARG" ]; then
  BASE=$(git -C "$ROOT" rev-parse --verify -q "$BASE_ARG^{commit}") || die "--base $BASE_ARG is not a commit"
elif [ "$NEEDS_BASE" = 1 ]; then
  BASE=$(git -C "$ROOT" merge-base HEAD origin/main 2>/dev/null) || BASE=""
fi
[ "$NEEDS_BASE" = 0 ] || [ -n "$BASE" ] || die "a <REVERT> row needs --base <ref> (the commit before the fix)"

PYTEST_CMD=()
if [ "$NEEDS_PY" = 1 ]; then
  if [ -n "${PYTEST:-}" ]; then read -r -a PYTEST_CMD <<<"$PYTEST"
  elif command -v pytest >/dev/null 2>&1; then PYTEST_CMD=(pytest)
  else PYTEST_CMD=("$PY" -m pytest)
  fi
fi

# --- workspace ----------------------------------------------------------------

WORK=$(mktemp -d "${TMPDIR:-/tmp}/mutants.XXXXXX")
PIDS=()
cleanup() {
  local p
  for p in "${PIDS[@]}"; do kill "$p" 2>/dev/null; done
  for p in "$WORK"/w*/pid; do [ -f "$p" ] && kill "$(cat "$p")" 2>/dev/null; done
  wait 2>/dev/null
  rm -rf "$WORK"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

# <old> and <new> reach Python through files, not argv: Git Bash rewrites an
# argument that looks like a path (one starting with /) on its way to a
# Windows program, which would turn an awk pattern into a C:/ path.
cat > "$WORK/apply.py" <<'PYEOF'
import sys
path, oldf, newf = sys.argv[1:4]
with open(oldf, encoding="utf-8", newline="") as f:
    old = f.read()
with open(newf, encoding="utf-8", newline="") as f:
    new = f.read()
try:
    with open(path, encoding="utf-8", newline="") as f:
        s = f.read()
except FileNotFoundError:
    sys.exit(4)
if old not in s:
    sys.exit(3)
with open(path, "w", encoding="utf-8", newline="") as f:
    f.write(s.replace(old, new, 1))
PYEOF

free_mb() {  # MemAvailable where the kernel reports it (Linux), else MemFree (Git Bash)
  [ -r "$MEMINFO" ] || { echo -1; return; }
  awk '/^MemAvailable:/ { a = $2 } /^MemFree:/ { f = $2 }
       END { v = (a != "" ? a : f); print (v == "" ? -1 : int(v / 1024)) }' "$MEMINFO"
}

note_memory() {
  local m; m=$(free_mb)
  [ "$m" -ge 0 ] && printf '%s\n' "$m" >> "$WORK/mem.log"
  printf '%s' "$m"
}

wait_for_memory() {  # wait_for_memory <worker>
  local m said=0
  while :; do
    m=$(note_memory)
    { [ "$m" -lt 0 ] || [ "$m" -ge "$MIN_FREE_MB" ]; } && return 0
    if [ $((said % 12)) -eq 0 ]; then
      printf '  (worker %s: free memory %s MB is under %s MB; waiting before the next break)\n' "$1" "$m" "$MIN_FREE_MB" >&2
      echo x >> "$WORK/waits"
    fi
    said=$((said + 1))
    sleep 5
  done
}

wgit() { git --git-dir="$WORK/w$1/git" --work-tree="$WORK/w$1/tree" -c core.autocrlf=false -c core.safecrlf=false "${@:2}"; }

# One copy per worker, never shared: a break edits files. A private git dir
# (outside the tree, so tests still see a plain directory) restores the copy
# between breaks and proves it is back to pristine.
prepare_copy() {  # prepare_copy <worker>
  local tree="$WORK/w$1/tree"
  mkdir -p "$tree" "$WORK/w$1/tmp"
  git -C "$ROOT" archive "$HEAD_SHA" | tar -x -C "$tree" || return 1
  wgit "$1" init -q || return 1
  wgit "$1" add -A -f || return 1
  wgit "$1" -c user.name=mutants -c user.email=mutants@invalid -c commit.gpgsign=false \
    commit -q --no-verify -m pristine || return 1
}

restore_copy() {  # restore_copy <worker>
  wgit "$1" reset -q --hard && wgit "$1" clean -fdxq &&
    [ -z "$(wgit "$1" status --porcelain)" ]
}

# run_tests <worker> <filter> <fail-fast 0|1> — sets VERDICT and DETAIL.
run_tests() {
  local n="$1" filter="$2" ff="$3" tree="$WORK/w$1/tree" out="$WORK/w$1/out" rc start ffenv spec file expr line
  rm -rf "$WORK/w$n/tmp"; mkdir -p "$WORK/w$n/tmp"
  if [ "$ff" = 1 ]; then ffenv=(SPARKLE_FAIL_FAST=1); else ffenv=(-u SPARKLE_FAIL_FAST); fi
  start=$SECONDS
  case "$filter" in
    py:*)
      spec="${filter#py:}"; file="${spec%% *}"; expr=""
      [ "$file" = "$spec" ] || expr="${spec#* }"
      local pyargs=(-q "$file")
      [ "$ff" = 1 ] && pyargs+=(-x)
      [ -n "$expr" ] && pyargs+=(-k "$expr")
      (cd "$tree" && exec env "${ffenv[@]}" TMPDIR="$WORK/w$n/tmp" \
        timeout -k 10 "$TIMEOUT" "${PYTEST_CMD[@]}" "${pyargs[@]}") > "$out" 2>&1 </dev/null &
      ;;
    *)
      (cd "$tree" && exec env "${ffenv[@]}" TMPDIR="$WORK/w$n/tmp" \
        timeout -k 10 "$TIMEOUT" bash tests/run.sh "$filter") > "$out" 2>&1 </dev/null &
      ;;
  esac
  # exec makes this pid timeout's own, so cleanup can stop a whole test run:
  # timeout passes a TERM on to everything it started.
  echo "$!" > "$WORK/w$n/pid"
  wait "$!"
  rc=$?
  rm -f "$WORK/w$n/pid"
  line=$(grep -v '^[[:space:]]*$' "$out" | tail -1 | cut -c1-120)

  # 124 is timeout's own word for it; 137 is a KILL, which also comes from
  # outside (memory), so it only counts as a timeout if the time was up.
  if [ "$rc" = 124 ] || { [ "$rc" = 137 ] && [ $((SECONDS - start)) -ge "$TIMEOUT" ]; }; then
    VERDICT=timeout; DETAIL="over ${TIMEOUT}s"; return
  fi

  case "$filter" in
    py:*)
      if [ "$rc" = 0 ] && grep -qE '^[0-9]+ passed' "$out"; then VERDICT=survived; DETAIL=""; return; fi
      if [ "$rc" = 1 ] && grep -qE '^[0-9]+ failed' "$out"; then
        DETAIL=$(grep -m1 '^FAILED ' "$out" | cut -c1-160)
        if [ -n "$DETAIL" ]; then VERDICT=killed; return; fi
      fi
      ;;
    *)
      if [ "$rc" = 0 ] && grep -qE '^all [0-9]+ passed \([0-9]+ files\)$' "$out"; then VERDICT=survived; DETAIL=""; return; fi
      if [ "$rc" = 1 ] && grep -qE '^[0-9]+ failed, [0-9]+ passed \([0-9]+ files\)$' "$out"; then
        # A failed case is proof. A line the runner wrote for a file that
        # crashed or was killed ("  FAIL  <...>") is not: memory pressure
        # produces exactly that.
        DETAIL=$(grep -m1 -E '^  FAIL  [^<]|^FAILED ' "$out" | sed 's/^ *//' | cut -c1-160)
        if [ -n "$DETAIL" ]; then VERDICT=killed; return; fi
        VERDICT=noverdict
        DETAIL="failed only through a crash: $(grep -m1 '^  FAIL  <' "$out" | sed 's/^ *//' | cut -c1-120)"
        return
      fi
      ;;
  esac
  VERDICT=noverdict; DETAIL="exit $rc, no summary line; last line: $line"
}

# do_job <worker> <phase> <k> — writes $WORK/<phase>/res.<k>: verdict TAB detail.
do_job() {
  local n="$1" phase="$2" k="$3" tree="$WORK/w$1/tree" i rc
  if [ "$phase" = base ]; then
    run_tests "$n" "${F[$k]}" 0
  else
    local id="${B_ID[$k]}"
    VERDICT=""; DETAIL=""
    for i in "${!R_ID[@]}"; do
      [ "${R_ID[$i]}" = "$id" ] || continue
      if [ "${R_NEW[$i]}" = "<REVERT>" ]; then
        MSYS_NO_PATHCONV=1 git -C "$ROOT" cat-file blob "$BASE:${R_FILE[$i]}" > "$tree/${R_FILE[$i]}" 2>/dev/null ||
          { VERDICT=invalid; DETAIL="${R_FILE[$i]} is not in base ${BASE:0:12}"; break; }
      else
        local new="${R_NEW[$i]}"
        [ "$new" = "<EMPTY>" ] && new=""
        printf '%s' "${R_OLD[$i]}" > "$WORK/w$n/old"
        printf '%s' "$new" > "$WORK/w$n/new"
        "$PY" "$WORK/apply.py" "$tree/${R_FILE[$i]}" "$WORK/w$n/old" "$WORK/w$n/new"
        rc=$?
        case "$rc" in
          0) ;;
          3) VERDICT=invalid; DETAIL="<old> not found in ${R_FILE[$i]}"; break ;;
          4) VERDICT=invalid; DETAIL="no file ${R_FILE[$i]}"; break ;;
          *) VERDICT=noverdict; DETAIL="could not apply the edit to ${R_FILE[$i]} (exit $rc)"; break ;;
        esac
      fi
    done
    if [ -z "$VERDICT" ]; then
      if [ -n "${B_ONLY[$k]}" ] && [ "${B_ONLY[$k]}" != "$OS" ]; then
        VERDICT=skipped; DETAIL="only provable on ${B_ONLY[$k]}; this run is on $OS"
      else
        run_tests "$n" "${B_FILTER[$k]}" 1
      fi
    fi
  fi
  printf '%s\t%s\n' "$VERDICT" "$DETAIL" > "$WORK/$phase/res.$k.tmp"
  restore_copy "$n" || {
    printf 'noverdict\tworker %s could not restore its copy afterwards\n' "$n" > "$WORK/$phase/res.$k.tmp"
    mv "$WORK/$phase/res.$k.tmp" "$WORK/$phase/res.$k"
    echo "mutants: worker $n could not restore its copy; it stops" >&2
    return 1
  }
  mv "$WORK/$phase/res.$k.tmp" "$WORK/$phase/res.$k"
}

# Workers claim jobs with mkdir, which is atomic: no two run the same one.
worker() {  # worker <n> <phase> <count>
  local n="$1" phase="$2" count="$3" k
  for ((k = 0; k < count; k++)); do
    mkdir "$WORK/$phase/claim.$k" 2>/dev/null || continue
    wait_for_memory "$n"
    do_job "$n" "$phase" "$k" || exit 1
  done
}

# run_phase <phase> <count> <printer> — results print in table order, as soon
# as each is ready, whatever order the workers finish in.
run_phase() {
  local phase="$1" count="$2" printer="$3" k p alive w
  mkdir -p "$WORK/$phase"
  PIDS=()
  for ((w = 1; w <= WORKERS; w++)); do
    worker "$w" "$phase" "$count" &
    PIDS+=("$!")
  done
  for ((k = 0; k < count; k++)); do
    while [ ! -e "$WORK/$phase/res.$k" ]; do
      alive=0
      for p in "${PIDS[@]}"; do kill -0 "$p" 2>/dev/null && alive=1; done
      if [ "$alive" = 0 ] && [ ! -e "$WORK/$phase/res.$k" ]; then
        printf 'noverdict\tno worker was left to run it\n' > "$WORK/$phase/res.$k"
        break
      fi
      note_memory >/dev/null
      sleep 1
    done
    IFS=$'\t' read -r VERDICT DETAIL < "$WORK/$phase/res.$k"
    "$printer" "$k"
  done
  wait
  PIDS=()
}

BASELINE_BAD=0
print_base() {
  case "$VERDICT" in
    survived) printf '  ok          %s\n' "${F[$1]}" ;;
    *) BASELINE_BAD=1
       printf '  RED         %s  (%s%s)\n' "${F[$1]}" "$VERDICT" "${DETAIL:+: $DETAIL}" ;;
  esac
}

declare -A COUNT=([killed]=0 [survived]=0 [noverdict]=0 [timeout]=0 [invalid]=0 [skipped]=0)
print_break() {
  local id="${B_ID[$1]}" f="${B_FILTER[$1]}"
  COUNT[$VERDICT]=$(( ${COUNT[$VERDICT]:-0} + 1 ))
  case "$VERDICT" in
    killed)    printf '  killed      %s  [%s]  %s\n' "$id" "$f" "$DETAIL" ;;
    survived)  printf '  SURVIVED    %s  [%s]\n' "$id" "$f" ;;
    noverdict) printf '  NO VERDICT  %s  [%s]  %s\n' "$id" "$f" "$DETAIL" ;;
    timeout)   printf '  TIMEOUT     %s  [%s]  %s; read it and decide\n' "$id" "$f" "$DETAIL" ;;
    invalid)   printf '  INVALID     %s  (%s)\n' "$id" "$DETAIL" ;;
    skipped)   printf '  skipped     %s  (%s)\n' "$id" "$DETAIL" ;;
    *)         printf '  NO VERDICT  %s  [%s]  unknown result %s\n' "$id" "$f" "$VERDICT" ;;
  esac
}

# --- run ----------------------------------------------------------------------

# No more workers than the larger phase has jobs.
WORKERS=$JOBS
most=${#B_ID[@]}; [ "${#F[@]}" -gt "$most" ] && most=${#F[@]}
[ "$WORKERS" -gt "$most" ] && WORKERS=$most

echo "mutants: $TABLE_NAME — ${#B_ID[@]} break(s), ${#F[@]} filter(s)"
echo "  copy of HEAD ${HEAD_SHA:0:12}${BASE:+, base ${BASE:0:12}}; $WORKERS worker(s); timeout ${TIMEOUT}s; OS $OS ($(uname -s))"
if [ -n "$(git -C "$ROOT" status --porcelain 2>/dev/null)" ]; then
  echo "mutants: WARNING — the working tree has uncommitted changes. The copies are of HEAD, so those changes are NOT tested. Commit first." >&2
fi

prep_pids=()
for ((w = 1; w <= WORKERS; w++)); do
  prepare_copy "$w" > "$WORK/prep.$w.log" 2>&1 &
  prep_pids+=("$!")
done
for p in "${prep_pids[@]}"; do
  wait "$p" || { cat "$WORK"/prep.*.log >&2; echo "mutants: could not build a copy of the tree" >&2; exit 1; }
done

echo
echo "baseline: every filter on an unbroken copy, without fail-fast"
run_phase base "${#F[@]}" print_base
if [ "$BASELINE_BAD" = 1 ]; then
  echo
  echo "mutants: the baseline is not green, so no break was run (a kill would prove nothing). Fix that first."
  exit 1
fi

echo
echo "breaks (SPARKLE_FAIL_FAST=1)"
run_phase brk "${#B_ID[@]}" print_break

lowest=$(sort -n "$WORK/mem.log" 2>/dev/null | head -1)
waits=0; [ -f "$WORK/waits" ] && waits=$(wc -l < "$WORK/waits")
echo
printf 'mutants: %s killed, %s survived, %s no verdict, %s timeout, %s invalid, %s skipped (on %s)\n' \
  "${COUNT[killed]}" "${COUNT[survived]}" "${COUNT[noverdict]}" "${COUNT[timeout]}" "${COUNT[invalid]}" "${COUNT[skipped]}" "$OS"
printf 'mutants: %ss with %s worker(s); lowest free memory %s; waited for memory %s time(s)\n' \
  "$SECONDS" "$WORKERS" "${lowest:-unknown}${lowest:+ MB}" "$((waits))" >&2

[ "${COUNT[killed]}" -gt 0 ] || exit 1
[ $(( COUNT[survived] + COUNT[noverdict] + COUNT[timeout] + COUNT[invalid] )) -eq 0 ]
