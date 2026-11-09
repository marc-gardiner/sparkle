#!/usr/bin/env bash
# Reports citations that may no longer say what they meant (ROADMAP.md Phase 82, the part merged
# from Phase 39). A doc or a comment that cites `path:N` was true when it was written; nothing
# asked again once the code under it moved. A hand check of ROADMAP.md on 2026-08-20 found 10 of
# 28 such citations pointing at the wrong line.
#
# The citation grammar is scripts/lib/citations.awk's (bare `path:N` or `path:N-M`, path from the
# repo root). Read its header for exactly what counts.
#
# Usage:
#   citation-staleness.sh [--base <rev>] [--repo <dir>] [-- <pathspec>...]
#     --repo <dir>   the repo to read (default: the one the current directory is in)
#     <pathspec>     which files' citations to read (default: every tracked text file but the
#                    ones left out below)
#
# TWO MODES, both pure git, no model:
#
#   sweep (no --base) -- every citation, checked with `git blame`: when the cited lines were last
#     changed in a later commit than the citing line, the citation is POSSIBLY STALE. Uncommitted
#     lines count as the newest of all. For a periodic look, and for /sparkle:doctor (C19).
#
#   --base <rev> -- only citations that point into a file changed between <rev> and the working
#     tree, so the cost follows the change, not the repo (context/affected-test-selection.md's
#     rule, applied to citations). A citation whose own line the change added or edited is taken
#     as written against the new file and is not checked. Any other was written against <rev>,
#     so its lines are carried through the diff:
#       STALE    a cited line was edited or deleted by the change
#       MOVED    the cited lines are untouched but now sit at other numbers (lines were added or
#                removed above them); the new numbers are printed
#       MISSING  the change deleted the cited file
#     A citation already past the end of its file at <rev> is not this change's doing and is not
#     reported. This mode reads the diff, not blame: blame on the working tree sees a shifted
#     line as old and calls the citation fine, and line shifts are most of the drift the hand
#     check found.
#
#   Both modes report MISSING for a cited file that is gone or shorter than the cited line.
#
# NOT READ: the root CHANGELOG.md and any other CHANGELOG.md, .sparkle/completed/,
# .sparkle/reflection/ and .sparkle/tasks/ (records of a task's run, whose Trust Ledger
# survivors and findings name the lines as they were then, on purpose), and node_modules/ and
# vendor/ (someone else's code). Untracked files are not read as citing files.
#
# THE PROXY'S KNOWN WEAKNESS. "The citing line is newer than the cited line" is reset by any edit
# to the citing line -- a typo fix, reflowed whitespace -- without anyone re-checking the claim,
# and --base trusts a citing line the change touched for the same reason. So a quiet report does
# not prove a citation true; a flagged one is worth a look. The fix, if this proves too noisy or
# too quiet in practice, is an explicit re-check marker carrying a hash of the cited lines. It is
# not built until this version's misses have been measured.
#
# Advisory: nothing blocks on it, so there is no override flag and nothing to override.
# Exit 0 = nothing flagged, 1 = citations flagged, 2 = usage/error.

set -uo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
die() { printf 'citation-staleness: %s\n' "$1" >&2; exit 2; }

BASE=""
REPO=""
SPECS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --base) [ $# -ge 2 ] || die "--base needs a revision"; BASE="$2"; shift 2 ;;
    --repo) [ $# -ge 2 ] || die "--repo needs a directory"; REPO="$2"; shift 2 ;;
    --) shift; SPECS=("$@"); break ;;
    -*) die "unknown flag '$1' -- this check is advisory and has no override flag" ;;
    *) die "usage: citation-staleness.sh [--base <rev>] [--repo <dir>] [-- <pathspec>...]" ;;
  esac
done

if [ -n "$REPO" ]; then
  [ -d "$REPO" ] || die "no such directory: $REPO"
  ROOT=$(git -C "$REPO" rev-parse --show-toplevel 2>/dev/null) || die "$REPO is not a git repository"
else
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository"
fi
G() { git -C "$ROOT" -c core.quotepath=false "$@"; }
if [ -n "$BASE" ]; then
  BASE_ID=$(G rev-parse --verify --quiet "$BASE^{commit}") || die "--base '$BASE' is not a commit"
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/citestale.XXXXXX") || die "cannot make a scratch folder"
trap 'rm -f "$WORK"/* 2>/dev/null; rmdir "$WORK" 2>/dev/null' EXIT

# The repo root's entries, now and (with --base) at <rev>: a citation's first segment must be one.
{
  G ls-files --cached --others --exclude-standard | sed 's,/.*,,'
  [ -n "$BASE" ] && G ls-tree --name-only "$BASE_ID"
} | sort -u > "$WORK/roots"

# Every citation in the citing files: citing-file TAB line TAB path TAB N TAB M. One git grep.
[ ${#SPECS[@]} -gt 0 ] || SPECS=(.)
G grep -n -I --no-color -E '[A-Za-z0-9_.@+/-]:[0-9]' -- "${SPECS[@]}" \
  ':(exclude,glob)**/CHANGELOG.md' ':(exclude).sparkle/completed' ':(exclude).sparkle/reflection' ':(exclude).sparkle/tasks' \
  ':(exclude,glob)**/node_modules/**' ':(exclude,glob)**/vendor/**' > "$WORK/hits"
rc=$?
[ "$rc" -le 1 ] || die "git grep failed in $ROOT (exit $rc)"
awk -v roots="$WORK/roots" -f "$SCRIPT_DIR/lib/citations.awk" "$WORK/hits" > "$WORK/cites" \
  || die "could not read the citations"
TOTAL=$(awk 'END { print NR }' "$WORK/cites")

# line_count <path> -- lines in the working-tree file, or -1 when it is not a file.
line_count() { if [ -f "$ROOT/$1" ]; then awk 'END { print NR }' "$ROOT/$1"; else echo -1; fi; }

: > "$WORK/out"
if [ -z "$BASE" ]; then
  # ---- sweep: blame ------------------------------------------------------------------------
  # Which lines of which files need a date: each citing line, and each cited line that exists.
  cut -f3 "$WORK/cites" | sort -u > "$WORK/targets"
  : > "$WORK/lens"
  while IFS= read -r p; do
    printf '%s\t%s\n' "$p" "$(line_count "$p")" >> "$WORK/lens"
  done < "$WORK/targets"
  awk -F'\t' 'NR == FNR { len[$1] = $2; next }
    { print $1 "\t" $2
      if (len[$3] >= $5) for (i = $4; i <= $5; i++) print $3 "\t" i }' \
    "$WORK/lens" "$WORK/cites" | sort -u > "$WORK/need"
  # One blame per file, for just the lines needed (-L<a>,<b> per run of lines). A file git does
  # not track has no history: all its lines are as new as an uncommitted edit.
  : > "$WORK/dates"
  NOW=$(date +%s)
  cut -f1 "$WORK/need" | sort -u > "$WORK/files"
  G ls-files > "$WORK/tracked" || die "git ls-files failed in $ROOT"
  while IFS= read -r f; do
    if ! grep -qxF -- "$f" "$WORK/tracked"; then
      awk -F'\t' -v f="$f" -v now="$NOW" '$1 == f { print f "\t" $2 "\t" now "\tuncommitted" }' "$WORK/need" >> "$WORK/dates"
      continue
    fi
    ranges=()
    while IFS= read -r r; do ranges+=("$r"); done < <(awk -F'\t' -v f="$f" '$1 == f { print $2 }' "$WORK/need" | sort -n | awk '
      NR == 1 { a = b = $1; next }
      $1 == b + 1 { b = $1; next }
      { print "-L" a "," b; a = b = $1 }
      END { if (NR) print "-L" a "," b }')
    G blame --porcelain "${ranges[@]}" -- "$f" > "$WORK/blame" 2>"$WORK/blame.err" \
      || die "git blame failed on $f: $(head -n 1 "$WORK/blame.err")"
    # An uncommitted line's committer-time is the moment blame ran, which differs between two
    # blame runs; every uncommitted line gets the one NOW instead, so two of them tie.
    awk -v f="$f" -v now="$NOW" '
      $1 ~ /^[0-9a-f]+$/ && (length($1) == 40 || length($1) == 64) && $3 ~ /^[0-9]+$/ { cur = $1; at[$3] = $1; next }
      /^committer-time / { t[cur] = $2 }
      END { for (l in at) { s = at[l]; u = (s ~ /^0+$/)
                            print f "\t" l "\t" (u ? now : t[s]) "\t" (u ? "uncommitted" : substr(s, 1, 7)) } }
    ' "$WORK/blame" >> "$WORK/dates"
  done < "$WORK/files"
  awk -F'\t' '
    FILENAME == ARGV[1] { len[$1] = $2; next }
    FILENAME == ARGV[2] { t[$1 SUBSEP $2] = $3; id[$1 SUBSEP $2] = $4; next }
    { cite = $1 ":" $2; ref = ($4 == $5) ? $3 ":" $4 : $3 ":" $4 "-" $5
      if (len[$3] < 0) { print "  MISSING  " cite " cites " ref " -- no such file"; next }
      if (len[$3] < $5) { print "  MISSING  " cite " cites " ref " -- " $3 " has " len[$3] " lines"; next }
      best = -1
      for (i = $4; i <= $5; i++) if (t[$3 SUBSEP i] + 0 > best) { best = t[$3 SUBSEP i] + 0; bid = id[$3 SUBSEP i] }
      mine = t[$1 SUBSEP $2] + 0
      if (best > mine)
        print "  STALE    " cite " cites " ref " -- possibly stale: the cited lines changed in " bid ", after the citing line (" id[$1 SUBSEP $2] ")"
    }' "$WORK/lens" "$WORK/dates" "$WORK/cites" >> "$WORK/out"
  SCOPE="$TOTAL citations, sweep"
else
  # ---- --base: carry each citation through the diff ----------------------------------------
  # One diff, read twice: the lines it added in each file (new numbers), and its hunks in <rev>'s
  # numbers. Status per path: M, D, A, T.
  G diff --no-renames --name-status "$BASE_ID" > "$WORK/status" || die "git diff failed against $BASE"
  G diff --no-renames -U0 --no-color "$BASE_ID" > "$WORK/diff" || die "git diff failed against $BASE"
  # A ---/+++ line is a file header only between "diff --git" and the first @@: with -U0, a
  # removed line that began "-- " reads "--- " too.
  awk '
    /^diff --git / { hdr = 1; next }
    hdr && /^--- / { o = substr($0, 5); sub(/\t$/, "", o); if (o != "/dev/null") o = substr(o, 3); next }
    hdr && /^\+\+\+ / { n = substr($0, 5); sub(/\t$/, "", n); if (n != "/dev/null") n = substr(n, 3)
                path = (o != "/dev/null") ? o : n; next }
    /^@@ / {
      hdr = 0
      split($2, A, ","); split($3, B, ",")
      a = substr(A[1], 2) + 0; b = (2 in A) ? A[2] + 0 : 1
      c = substr(B[1], 2) + 0; d = (2 in B) ? B[2] + 0 : 1
      print "H\t" path "\t" a "\t" b "\t" c "\t" d
      if (n != "/dev/null") for (i = c; i < c + d; i++) print "N\t" n "\t" i
    }' "$WORK/diff" > "$WORK/hunks"
  # Lines in each changed file at <rev>, to leave out a citation that was already broken there.
  : > "$WORK/baselens"
  while IFS=$'\t' read -r st p; do
    [ "$st" = A ] && continue
    printf '%s\t%s\n' "$p" "$(G show "$BASE_ID:$p" 2>/dev/null | awk 'END { print NR }')" >> "$WORK/baselens"
  done < "$WORK/status"
  awk -F'\t' -v sf="$WORK/inscope" '
    FILENAME == ARGV[1] { st[$2] = $1; next }
    FILENAME == ARGV[2] { blen[$1] = $2; next }
    FILENAME == ARGV[3] {
      if ($1 == "H") { k = ++nh[$2]; ha[$2, k] = $3; hb[$2, k] = $4; hd[$2, k] = $6 - $4 }
      else if ($1 == "N") added[$2 SUBSEP $3] = 1
      next
    }
    !(($3) in st) { next }
    { inscope++ }
    added[$1 SUBSEP $2] { next }
    { cite = $1 ":" $2; ref = ($4 == $5) ? $3 ":" $4 : $3 ":" $4 "-" $5; f = $3; N = $4; M = $5
      if (blen[f] < M) next
      if (st[f] == "D") { print "  MISSING  " cite " cites " ref " -- this change deleted " f; next }
      off = 0; hit = 0
      for (k = 1; k <= nh[f]; k++) {
        a = ha[f, k]; b = hb[f, k]
        if (b > 0) {
          if (a <= M && a + b - 1 >= N) { hit = 1; break }
          if (a + b - 1 < N) off += hd[f, k]
        } else {
          if (a >= N && a < M) { hit = 1; break }
          if (a < N) off += hd[f, k]
        }
      }
      if (hit) { print "  STALE    " cite " cites " ref " -- this change edited or deleted a cited line"; next }
      if (off != 0) {
        now = (N == M) ? f ":" (N + off) : f ":" (N + off) "-" (M + off)
        print "  MOVED    " cite " cites " ref " -- those lines are now " now
      }
    }
    END { print inscope + 0 > sf }' \
    "$WORK/status" "$WORK/baselens" "$WORK/hunks" "$WORK/cites" >> "$WORK/out"
  SCOPE="$(cat "$WORK/inscope") of $TOTAL citations point into files changed since $(printf '%s' "$BASE_ID" | cut -c1-7)"
fi

FLAGGED=$(awk 'END { print NR }' "$WORK/out")
echo "citation-staleness: $SCOPE"
cat "$WORK/out"
if [ "$FLAGGED" -gt 0 ]; then
  echo "VERDICT: $FLAGGED citation(s) flagged"
  exit 1
fi
echo "VERDICT: no citation flagged"
exit 0
