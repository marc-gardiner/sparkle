#!/usr/bin/env bash
# Diff coverage: the share of the lines this phase changed that a test ran (ROADMAP.md Phase 87,
# Wave 3a; docs/quality-programme-design.md § Diff coverage per phase). The same scoping as
# context/affected-test-selection.md: the lines this phase wrote, not a global percentage.
#
# It reads the report a project's coverage command writes, in either of two formats:
#   LCOV       the tracefile geninfo writes: `SF:<file>` opens a section, `DA:<line>,<count>[,…]`
#              is one instrumented line, `end_of_record` closes it
#              (https://github.com/linux-test-project/lcov/blob/master/docs/man/geninfo.rst).
#   Cobertura  XML: <class filename="…"> holds <lines><line number="…" hits="…"/>, filenames
#              relative to a <source> when one is given
#              (https://github.com/cobertura/web/blob/master/htdocs/xml/coverage-04.dtd;
#              coverage.py writes it, https://coverage.readthedocs.io/en/latest/commands/cmd_xml.html).
#
# The changed lines are the phase's: every file changed since HEAD, tracked or untracked (as
# scripts/quality-evidence.sh's phase_files lists them), less .sparkle/ and deleted files. In a
# file HEAD has, the added and modified lines of `git diff -U0 HEAD`; in one it lacks, every line.
#
# The reading:
#   executable  a changed line the report lists (a DA line, a <line> element)
#   covered     an executable line whose count is above zero (a line listed twice: any count)
#   reading     covered / executable, floored to four places (never rounded up to a pass)
# A changed file the report does not list is a source file when the report lists some file with
# its extension. Such a file is left out and named (`not in report: <path>`); when the report
# lists none of the changed source files, the reading is not covered. A changed file of a kind
# the report never lists (README.md under a Python report) is not source, and is not named.
#
# Usage:
#   diff-coverage.sh --report <path> [<repo>]
#       Read <path> (relative to the repo root unless absolute) and print the reading.
#   diff-coverage.sh --run <command> --report <path> [<repo>]
#       Build's verifier, its test run: run <command> from the repo root (its output passes through), then read
#       the report it wrote and keep the reading for this HEAD in <git dir>/sparkle-coverage.
#       Exit is the command's own, so the test result is the command's; the reading is
#       report-only here. A report the run did not write is not read.
#   diff-coverage.sh --kept [<repo>]
#       Build's Sparkle-files update: print the reading the last --run kept, if it ran since HEAD.
#       scripts/quality-evidence.sh reads diff-coverage through this.
#   <repo> defaults to the current directory.
#
# Output, last line: `coverage: <reading> (<c> of <n> changed executable lines covered)`,
# `coverage: skipped — <why>` or `coverage: not covered — <why>`, after any `not in report:`
# and `ambiguous in report:` lines.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit (without --run) 0 = a reading or skipped, 1 = not covered, 2 = usage/error.

set -uo pipefail

die() { printf 'diff-coverage: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/kept-record.sh
. "$SCRIPT_DIR/lib/kept-record.sh"

USAGE="usage: diff-coverage.sh [--run <command>] --report <path> [<repo>] | --kept [<repo>]"
REPORT="" CMD="" RUN=0 KEPT=0 REPO=""
while [ $# -gt 0 ]; do
  case "$1" in
    --report) [ $# -ge 2 ] || die "--report takes a path"; REPORT="$2"; shift 2 ;;
    --run) [ $# -ge 2 ] && [ -n "$2" ] || die "--run takes the coverage command"; CMD="$2"; RUN=1; shift 2 ;;
    --kept) KEPT=1; shift ;;
    -*) die "unknown flag '$1' — the flags are --report, --run and --kept; there is no override" ;;
    *) [ -z "$REPO" ] || die "one repo only — $USAGE"; REPO="$1"; shift ;;
  esac
done
[ -n "$REPO" ] || REPO=.
if [ "$KEPT" = 1 ]; then
  [ -z "$REPORT" ] && [ "$RUN" = 0 ] || die "--kept prints what --run kept; it takes no --report or --run"
else
  [ -n "$REPORT" ] || die "$USAGE"
fi
ROOT=$(git -C "$REPO" rev-parse --show-toplevel 2>/dev/null) || die "not a git repository: $REPO"
KEEP="$(git -C "$ROOT" rev-parse --absolute-git-dir)/sparkle-coverage"
HEAD_ID=$(git -C "$ROOT" rev-parse -q --verify HEAD 2>/dev/null) || HEAD_ID=none

# --- --kept -------------------------------------------------------------------------------
if [ "$KEPT" = 1 ]; then
  first=""
  [ -f "$KEEP" ] && first=$(head -n 1 "$KEEP" | tr -d '\r')
  if [ "$first" != "head: $HEAD_ID" ]; then
    printf 'coverage: not covered — no coverage run was kept since HEAD (the verifier ran no coverage command: .sparkle/profile.md § Commands § Coverage)\n'
    exit 1
  fi
  # BUG-341: HEAD does not move inside a phase, so the record also has to be for this code.
  if ! kept_record_ok "$KEEP" "$ROOT"; then
    printf 'coverage: not covered — the code changed after the coverage run the verifier kept; run the verifier again\n'
    exit 1
  fi
  body=$(sed -n '3,$p' "$KEEP" | tr -d '\r')
  printf '%s\n' "$body"
  case "$(printf '%s\n' "$body" | tail -n 1)" in "coverage: not covered — "*|"") exit 1 ;; esac
  exit 0
fi

case "$REPORT" in /*|[A-Za-z]:*) RPATH="$REPORT" ;; *) RPATH="$ROOT/$REPORT" ;; esac

# --- --run: the coverage command, then whether it wrote the report ------------------------
CMD_RC=0 NOTE=""
if [ "$RUN" = 1 ]; then
  stamp=$(mktemp "${TMPDIR:-/tmp}/dc-stamp.XXXXXX") || die "cannot make a temp file"
  before=absent
  [ -f "$RPATH" ] && before=$(cksum < "$RPATH")
  (cd "$ROOT" && bash -c "$CMD" < /dev/null); CMD_RC=$?
  if [ "$CMD_RC" -ne 0 ]; then NOTE="the coverage command failed (exit $CMD_RC)"
  elif [ ! -f "$RPATH" ]; then NOTE="the coverage command wrote no report at $REPORT"
  elif [ "$before" != absent ] && ! [ "$RPATH" -nt "$stamp" ] && [ "$(cksum < "$RPATH")" = "$before" ]; then
    NOTE="the coverage command did not write $REPORT"
  fi
  rm -f "$stamp"
fi

# --- read the report ----------------------------------------------------------------------
LCOV_AWK='
{ sub(/\r$/, "") }
/^SF:/ { if (insec) { print "E\ta section has no end_of_record (truncated?)"; bad = 1; exit }
         f = substr($0, 4); print "F\t" f; insec = 1; n++; next }
/^DA:/ {
  if (!insec) { print "E\tline " NR ": DA outside an SF section"; bad = 1; exit }
  split(substr($0, 4), p, ",")
  if (p[1] !~ /^[0-9]+$/ || p[2] !~ /^-?[0-9]+([.][0-9]+)?$/) { print "E\tline " NR ": " $0 " is not DA:<line>,<count>"; bad = 1; exit }
  print "L\t" f "\t" (p[1] + 0) "\t" ((p[2] + 0 > 0) ? 1 : 0); next
}
/^end_of_record[[:space:]]*$/ { insec = 0; next }
END { if (bad) exit; if (insec) print "E\ta section has no end_of_record (truncated?)"
      else if (!n) print "E\tit lists no source file (no SF: line)" }
'
# RS is ">": each record is the text before one tag, then the tag itself after its "<".
COB_AWK='
function attr(t, name,   s) {
  if (!match(t, "[[:space:]]" name "=(\"[^\"]*\"|\047[^\047]*\047)")) return ""
  s = substr(t, RSTART + length(name) + 3, RLENGTH - length(name) - 4)
  gsub(/&lt;/, "<", s); gsub(/&gt;/, ">", s); gsub(/&quot;/, "\"", s); gsub(/&apos;/, "\047", s); gsub(/&amp;/, "\\&", s)
  return s
}
{
  i = 0; s = $0
  while ((j = index(s, "<")) > 0) { i += j; s = substr(s, j + 1) }
  if (!i) next
  text = substr($0, 1, i - 1); tag = substr($0, i + 1)
  name = tag; sub(/[[:space:]].*$/, "", name); sub(/\/$/, "", name)
  if (name == "coverage") cov = 1
  else if (name == "/coverage") closed = 1
  else if (name == "/source") { gsub(/^[[:space:]]+|[[:space:]]+$/, "", text); if (text != "") print "S\t" text }
  else if (name == "class") {
    f = attr(tag, "filename")
    if (f == "") { print "E\ta <class> has no filename"; bad = 1; exit }
    print "F\t" f; incls = 1; n++
  }
  else if (name == "/class") incls = 0
  else if (name == "line") {
    num = attr(tag, "number"); hits = attr(tag, "hits")
    if (!incls || num !~ /^[0-9]+$/ || hits !~ /^[0-9]+$/) {
      print "E\ta <line> in " (incls ? f : "no <class>") " has no whole-number number and hits"; bad = 1; exit
    }
    print "L\t" f "\t" (num + 0) "\t" ((hits + 0 > 0) ? 1 : 0)
  }
}
END { if (bad) exit
      if (!cov) print "E\tno <coverage> element"
      else if (!closed) print "E\tno closing </coverage> (truncated?)"
      else if (!n) print "E\tit lists no source file (no <class>)" }
'

PARSED=$(mktemp "${TMPDIR:-/tmp}/dc-parsed.XXXXXX") || die "cannot make a temp file"
CHANGED=$(mktemp "${TMPDIR:-/tmp}/dc-changed.XXXXXX") || die "cannot make a temp file"
trap 'rm -f "$PARSED" "$CHANGED"' EXIT

OUT=()
finish() { # <last line>: print it (after OUT), keep it after --run, and exit
  local l rc
  OUT+=("$1")
  for l in "${OUT[@]}"; do printf '%s\n' "$l"; done
  if [ "$RUN" = 1 ]; then
    { printf 'head: %s\n' "$HEAD_ID"; kept_code_line "$ROOT"; printf '%s\n' "${OUT[@]}"; } > "$KEEP" || die "cannot write $KEEP"
    exit "$CMD_RC"
  fi
  case "$1" in "coverage: not covered — "*) rc=1 ;; *) rc=0 ;; esac
  exit "$rc"
}

[ -z "$NOTE" ] || finish "coverage: not covered — $NOTE"
[ -f "$RPATH" ] || finish "coverage: not covered — no report at $REPORT"
head1=$(grep -m 1 '[^[:space:]]' "$RPATH" 2>/dev/null | tr -d '\r' | sed 's/^[[:space:]]*//')
case "$head1" in
  "") finish "coverage: not covered — $REPORT is empty" ;;
  "<"*) KIND="Cobertura report"; awk -v RS='>' "$COB_AWK" "$RPATH" > "$PARSED" ;;
  [[:upper:]]*:*|end_of_record*) KIND="LCOV tracefile"; awk "$LCOV_AWK" "$RPATH" > "$PARSED" ;;
  *) finish "coverage: not covered — $REPORT is neither an LCOV tracefile nor a Cobertura XML report" ;;
esac
err=$(awk -F '\t' '$1 == "E" { print $2; exit }' "$PARSED")
[ -z "$err" ] || finish "coverage: not covered — $REPORT is not a readable $KIND: $err"

# --- the phase's changed lines ------------------------------------------------------------
# C <TAB> path           a changed file considered
# L <TAB> path <TAB> n   one of its added or modified lines
while IFS= read -r -d '' f; do
  case "$f" in .sparkle/*) continue ;; esac
  [ -f "$ROOT/$f" ] || continue
  [ "$ROOT/$f" = "$RPATH" ] && continue   # the report, when it sits in the repo
  printf 'C\t%s\n' "$f"
  if git -C "$ROOT" cat-file -e "HEAD:$f" 2>/dev/null; then
    git -C "$ROOT" diff -U0 --no-color --no-ext-diff --no-textconv --no-renames HEAD -- "$f" 2>/dev/null \
      | awk -v f="$f" '/^@@ / {
          if (!match($0, /\+[0-9]+(,[0-9]+)?/)) next
          s = substr($0, RSTART + 1, RLENGTH - 1); c = 1
          if (index(s, ",")) { c = substr(s, index(s, ",") + 1) + 0; s = substr(s, 1, index(s, ",") - 1) }
          for (k = 0; k < c; k++) print "L\t" f "\t" (s + k)
        }'
  else
    awk -v f="$f" '{ print "L\t" f "\t" NR }' "$ROOT/$f"
  fi
done < <({ git -C "$ROOT" diff -z --name-only HEAD 2>/dev/null
           git -C "$ROOT" ls-files -z --others --exclude-standard 2>/dev/null; } | sort -zu) > "$CHANGED"

# --- intersect ----------------------------------------------------------------------------
# Paths are compared with \ as /, a drive C:/ as /c/, and the repo root (git's and the shell's
# spelling of it) taken off. A relative report path is read under each Cobertura <source>, or
# from the root when there is none; one that matches no
# changed file exactly may still match by its tail, either way round (a report written in a
# subfolder, or on another machine). A changed file that matches two report files is left out,
# and counts as one the report does not list.
ROOT_SH=$(cd "$ROOT" && pwd -P)
JOIN_AWK='
function norm(p) {
  gsub(/\\/, "/", p)
  if (p ~ /^[A-Za-z]:\//) p = "/" tolower(substr(p, 1, 1)) substr(p, 3)
  while (sub(/\/\.\//, "/", p)) {}
  sub(/^\.\//, "", p)
  return p
}
function rel(p) {
  if (r1 != "" && index(p, r1 "/") == 1) return substr(p, length(r1) + 2)
  if (r2 != "" && index(p, r2 "/") == 1) return substr(p, length(r2) + 2)
  return p
}
function ext(p,   b) { b = p; sub(/^.*\//, "", b); if (!match(b, /\.[^.]+$/)) return ""; return substr(b, RSTART) }
function tail(a, b) { return length(a) > length(b) && substr(a, length(a) - length(b)) == "/" b }
BEGIN { FS = "\t"; r1 = norm(root1); r2 = norm(root2) }
FNR == NR {
  if ($1 == "S") { src[++ns] = norm($2); next }
  if ($1 == "F") { if (!($2 in seen)) { seen[$2] = 1; rf[++nf] = $2 }; next }
  if ($1 == "L") { exe[$2 SUBSEP $3] = 1; if ($4 == 1) cov[$2 SUBSEP $3] = 1 }
  next
}
$1 == "C" { cf[++nc] = $2; next }
$1 == "L" { ch[$2] = ch[$2] " " $3; next }
END {
  # every spelling of every report file: as written, or, relative under a <source>, joined to each
  for (i = 1; i <= nf; i++) {
    p = norm(rf[i]); k = 0
    if (p ~ /^\// || !ns) cand[i, ++k] = rel(p)
    else for (s = 1; s <= ns; s++) cand[i, ++k] = rel(norm(src[s] "/" p))
    nk[i] = k
    for (j = 1; j <= k; j++) { e = ext(cand[i, j]); if (e != "") exts[e] = 1 }
  }
  for (c = 1; c <= nc; c++) {
    P = cf[c]; hit = ""; nh = 0
    for (i = 1; i <= nf && !nh; i++) for (j = 1; j <= nk[i]; j++) if (cand[i, j] == P) { hit = rf[i]; nh = 1; break }
    if (!nh) for (i = 1; i <= nf; i++) for (j = 1; j <= nk[i]; j++) {
      q = cand[i, j]
      if (tail(q, P) || (q !~ /^\// && tail(P, q))) { if (hit != rf[i]) { nh++; hit = rf[i] }; break }
    }
    if (nh > 1) { print "ambiguous in report: " P; missing = missing (nmiss++ ? ", " : "") P; continue }
    if (!nh) { if (ext(P) in exts) { print "not in report: " P; missing = missing (nmiss++ ? ", " : "") P }; continue }
    listed++
    n = split(ch[P], ls, " ")
    for (k = 1; k <= n; k++) if ((hit SUBSEP ls[k]) in exe) { tot++; if ((hit SUBSEP ls[k]) in cov) got++ }
  }
  if (!listed && nmiss) { print "coverage: not covered — the report lists none of the " nmiss " changed source file(s): " missing; exit }
  if (!tot) { print "coverage: skipped — no executable line changed"; exit }
  q = int(got * 10000 / tot); s = sprintf("%d.%04d", int(q / 10000), q % 10000)
  sub(/0+$/, "", s); sub(/\.$/, "", s)
  print "coverage: " s " (" (got + 0) " of " tot " changed executable lines covered)"
}
'
RES=$(awk -v root1="$ROOT" -v root2="$ROOT_SH" "$JOIN_AWK" "$PARSED" "$CHANGED") || die "the intersection failed"
last=""
while IFS= read -r l; do
  [ -n "$l" ] || continue
  if [ -n "$last" ]; then OUT+=("$last"); fi
  last="$l"
done <<< "$RES"
[ -n "$last" ] || die "the intersection printed nothing"
finish "$last"
