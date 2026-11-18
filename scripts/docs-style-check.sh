#!/usr/bin/env bash
# Checks the human-facing docs against docs/writing-guide.md, with a script and no model.
# A short sentence can still be unclear, so this is a floor, not proof of plain language.
#
# Six checks, each with an id:
#   long-sentence    a sentence of more than 25 words (split on . ! ? ; and :)
#   jargon           a term from docs/style-jargon.txt whose first use in a file has no
#                    explanation ("(", a dash, "is", "means" or a colon within 20 words)
#   filler           utilize, leverage, in order to, simply, just, obviously, please note,
#                    it should be noted
#   command-example  a commands/*.md with no `## Usage` block holding an example, or a command
#                    docs/user-guide.md shows in no code block
#   wall             a paragraph of more than 100 words in a section with no code block, table
#                    or list
#   title-case       a heading with more than half its words capitalised
#
# What it reads: README.md and docs/*.md (not the design records listed in SKIP below), and
# commands/*.md for command-example. Prose only: code blocks, tables, inline code, link targets
# and HTML tags are not read. A paragraph carrying <!-- style-ok --> is skipped.
#
# The baseline, docs/style-baseline.tsv (check, file, count), holds today's counts. A check is
# over baseline when a file has more findings than its baseline row (no row means 0), so a
# change cannot make a doc worse. `--write-baseline` rewrites it from the current docs; run it
# after a rewrite lowers the numbers.
#
# filler and command-example block; the rest advise (exit 0). To make a check block, put its id in BLOCKING below; it
# then exits 1 when that check is over baseline in any file. That one line is the whole change.
#
# Usage:
#   docs-style-check.sh [--repo <dir>] [--baseline <file>] [--verbose] [--blocking "<ids>"]
#   docs-style-check.sh [--repo <dir>] [--baseline <file>] --write-baseline
#     --verbose      list every finding, not only those over baseline
#     --blocking     also treat these check ids as blocking for this run (stricter only)
# Exit 0 = nothing blocking is over baseline, 1 = a blocking check is over baseline, 2 = usage/error.

set -uo pipefail

# Check ids that block. Empty = every check is advisory.
BLOCKING="filler command-example"

ALL_CHECKS="long-sentence jargon filler command-example wall title-case"
# Design records are written for maintainers (docs/writing-guide.md), so they are not read.
SKIP="docs/quality-programme-design.md docs/story-complete-integration-design.md docs/agentic-archaeology-design.md docs/whole-repo-sweeps-design.md"

die() { printf 'docs-style-check: %s\n' "$1" >&2; exit 2; }

REPO=""
BASELINE=""
WRITE=0
VERBOSE=0
EXTRA=""
while [ $# -gt 0 ]; do
  case "$1" in
    --repo) [ $# -ge 2 ] || die "--repo needs a directory"; REPO="$2"; shift 2 ;;
    --baseline) [ $# -ge 2 ] || die "--baseline needs a file"; BASELINE="$2"; shift 2 ;;
    --blocking) [ $# -ge 2 ] || die "--blocking needs check ids"; EXTRA="$2"; shift 2 ;;
    --write-baseline) WRITE=1; shift ;;
    --verbose) VERBOSE=1; shift ;;
    *) die "unknown argument '$1' -- this check is advisory and has no override flag" ;;
  esac
done

if [ -n "$REPO" ]; then
  [ -d "$REPO" ] || die "no such directory: $REPO"
  ROOT=$(git -C "$REPO" rev-parse --show-toplevel 2>/dev/null) || die "$REPO is not a git repository"
else
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository"
fi
[ -n "$BASELINE" ] || BASELINE="$ROOT/docs/style-baseline.tsv"

for id in $EXTRA; do
  case " $ALL_CHECKS " in *" $id "*) ;; *) die "unknown check id '$id'" ;; esac
done
BLOCKING="$BLOCKING $EXTRA"

WORK=$(mktemp -d "${TMPDIR:-/tmp}/docsstyle.XXXXXX") || die "cannot make a scratch folder"
trap 'rm -f "$WORK"/* 2>/dev/null; rmdir "$WORK" 2>/dev/null' EXIT

# The one fence rule, shared with scripts/doc-accuracy.sh (scripts/lib/md-fence.awk). Docs may
# indent a fence inside a list item, so no indent limit applies here.
FENCE_LIB="$(dirname "${BASH_SOURCE[0]}")/lib/md-fence.awk"

G() { git -C "$ROOT" -c core.quotepath=false "$@"; }

# The files to read: README.md and docs/*.md, tracked or new, minus the design records.
G ls-files --cached --others --exclude-standard -- README.md 'docs/*.md' | sort -u > "$WORK/files.all" \
  || die "git ls-files failed in $ROOT"
: > "$WORK/files"
while IFS= read -r f; do
  skip=0
  for s in $SKIP; do [ "$f" = "$s" ] && skip=1; done
  [ -f "$ROOT/$f" ] && [ "$skip" = 0 ] && printf '%s\n' "$f" >> "$WORK/files"
done < "$WORK/files.all"

# Jargon terms: one per line, # starts a comment.
JARGON="$ROOT/docs/style-jargon.txt"
if [ -f "$JARGON" ]; then
  sed -e 's/\r$//' -e '/^[[:space:]]*#/d' -e '/^[[:space:]]*$/d' "$JARGON" | tr 'A-Z' 'a-z' > "$WORK/jargon"
else
  : > "$WORK/jargon"
fi

# One pass over a file's prose; prints "<check><TAB><line><TAB><message>".
cat > "$WORK/prose.awk" <<'AWK'
function clean(s) {
  gsub(/\r/, "", s)
  gsub(/`[^`]*`/, "code", s)
  gsub(/\]\([^)]*\)/, "]", s)
  gsub(/[\[\]]/, "", s)
  gsub(/<[^>]*>/, "", s)
  gsub(/\*\*|__/, "", s)
  return s
}
function nwords(s,   w) { return split(s, w, " ") }
function seen_terms(text,   i, t, pad) {
  pad = " " tolower(text) " "
  gsub(/[^a-z0-9 -]/, " ", pad)
  for (i = 1; i <= nterm; i++) {
    t = term[i]
    if (!(t in known) && index(pad, " " t " ") > 0) known[t] = 1
  }
}
function jargon_scan(text, ln,   i, t, pad, p, rest, w, n, k, tail) {
  pad = " " tolower(text) " "
  gsub(/[^a-z0-9 -]/, " ", pad)
  for (i = 1; i <= nterm; i++) {
    t = term[i]
    if (t in known) continue
    p = index(pad, " " t " ")
    if (p == 0) continue
    known[t] = 1
    # Use the original text for the explanation marks: it still has ( and dashes.
    rest = tolower(text)
    p = index(rest, t)
    tail = substr(rest, p + length(t))
    n = split(tail, w, " ")
    tail = ""
    for (k = 1; k <= n && k <= 20; k++) tail = tail " " w[k]
    if (tail !~ /\(|—|--| is | means |:/ && substr(rest, p + length(t), 1) !~ /[(:]/)
      print "jargon\t" ln "\t\"" t "\" is used without an explanation"
  }
}
function flush_para(   txt, n, i, j, s, m, w, lc, ln) {
  if (para == "") return
  ln = pstart
  if (para ~ /style-ok/) { para = ""; return }
  txt = clean(para)
  m = nwords(txt)
  if (!plist && m > 100) { nwall++; wallln[nwall] = ln; wallw[nwall] = m }
  lc = " " tolower(txt) " "
  gsub(/[^a-z' ]/, " ", lc)
  for (i = 1; i <= nfill; i++)
    if (index(lc, " " fill[i] " ") > 0) print "filler\t" ln "\t\"" fill[i] "\""
  jargon_scan(txt, ln)
  gsub(/[.!?;:]+ +/, "\n", txt)
  n = split(txt, s, "\n")
  for (i = 1; i <= n; i++) {
    j = nwords(s[i])
    if (j > 25) {
      split(s[i], w, " ")
      print "long-sentence\t" ln "\t" j " words: " w[1] " " w[2] " " w[3] " " w[4] " " w[5] " ..."
    }
  }
  para = ""
}
function end_section(   i) {
  if (!sect_struct)
    for (i = 1; i <= nwall; i++)
      print "wall\t" wallln[i] "\tparagraph of " wallw[i] " words with no code block, table or list"
  nwall = 0
  sect_struct = 0
}
function heading(h, ln,   n, w, i, caps, cnt, first) {
  h = clean(h)
  sub(/^[0-9]+\.[ ]+/, "", h)
  sub(/[ ]+#+[ ]*$/, "", h)
  seen_terms(h)
  n = split(h, w, " ")
  cnt = 0; caps = 0
  for (i = 1; i <= n; i++) {
    if (w[i] !~ /^[A-Za-z]/) continue
    cnt++
    if (w[i] ~ /^[A-Z][a-z]/ && w[i] !~ /^[A-Z][a-z]*[A-Z]/) caps++
  }
  # The first word is capitalised in sentence case too, so it does not count.
  if (w[1] ~ /^[A-Z][a-z]/) { caps--; }
  if (w[1] ~ /^[A-Za-z]/) cnt--
  if (cnt >= 2 && caps * 2 > cnt)
    print "title-case\t" ln "\theading in Title Case: " h
}
BEGIN {
  while ((getline line < jfile) > 0) term[++nterm] = line
  close(jfile)
  nfill = 0
  fill[++nfill] = "utilize"; fill[++nfill] = "utilizes"; fill[++nfill] = "utilized"
  fill[++nfill] = "utilizing"; fill[++nfill] = "leverage"; fill[++nfill] = "leverages"
  fill[++nfill] = "leveraged"; fill[++nfill] = "leveraging"; fill[++nfill] = "in order to"
  fill[++nfill] = "simply"; fill[++nfill] = "just"; fill[++nfill] = "obviously"
  fill[++nfill] = "please note"; fill[++nfill] = "it should be noted"
  infence = 0; infront = 0; para = ""; sect_struct = 0; nwall = 0
}
{
  line = $0
  sub(/\r$/, "", line)
  if (NR == 1 && line ~ /^---[ ]*$/) { infront = 1; next }
  if (infront) { if (line ~ /^---[ ]*$/) infront = 0; next }
  if (infence) {
    if (fence_closes(line, 99999)) { flush_para(); infence = 0 }
    next
  }
  if (fence_opens(line, 99999)) {
    flush_para()
    sect_struct = 1
    infence = 1
    next
  }
  if (line ~ /^#+[ ]/) {
    flush_para(); end_section()
    h = line; sub(/^#+[ ]+/, "", h)
    heading(h, NR)
    next
  }
  if (line ~ /^[ ]*\|/) { flush_para(); sect_struct = 1; seen_terms(clean(line)); next }
  if (line ~ /^[ ]*$/) { flush_para(); next }
  if (line ~ /^[ ]*([-*+]|[0-9]+[.)])[ ]/) {
    flush_para(); sect_struct = 1
    sub(/^[ ]*([-*+]|[0-9]+[.)])[ ]+/, "", line)
    para = line; pstart = NR; plist = 1
    next
  }
  sub(/^[ ]*>[ ]?/, "", line)
  if (para == "") { pstart = NR; plist = 0 }
  para = (para == "" ? line : para " " line)
}
END { flush_para(); end_section() }
AWK

# Prose checks over each file.
: > "$WORK/findings"
while IFS= read -r f; do
  awk -v jfile="$WORK/jargon" -f "$FENCE_LIB" -f "$WORK/prose.awk" "$ROOT/$f" 2>/dev/null \
    | awk -F'\t' -v f="$f" '{ print $1 "\t" f "\t" $2 "\t" $3 }' >> "$WORK/findings"
done < "$WORK/files"

# command-example: each command file has a `## Usage` block with an example, and the user guide
# shows the command in a code block.
cat > "$WORK/usage.awk" <<'AWK'
{ sub(/\r$/, "") }
/^## /  { inusage = ($0 ~ /^## Usage/); if (inusage) hasusage = 1 }
/^[ ]*(```|~~~)/ { if (inusage) hasfence = 1 }
END { if (!hasusage) print "no ## Usage section"; else if (!hasfence) print "## Usage has no example block" }
AWK
cat > "$WORK/fenced.awk" <<'AWK'
{ sub(/\r$/, "") }
infence { if (fence_closes($0, 99999)) infence = 0; else print; next }
fence_opens($0, 99999) { infence = 1 }
AWK
GUIDE="$ROOT/docs/user-guide.md"
[ -f "$GUIDE" ] && awk -f "$FENCE_LIB" -f "$WORK/fenced.awk" "$GUIDE" > "$WORK/guide.code" || : > "$WORK/guide.code"
for c in "$ROOT"/commands/*.md; do
  [ -f "$c" ] || continue
  name=$(basename "$c" .md)
  rel="commands/$name.md"
  msg=$(awk -f "$WORK/usage.awk" "$c")
  [ -n "$msg" ] && printf 'command-example\t%s\t1\t%s\n' "$rel" "$msg" >> "$WORK/findings"
  if [ -f "$GUIDE" ] && ! grep -Eq "/sparkle:$name([^A-Za-z-]|$)" "$WORK/guide.code"; then
    printf 'command-example\t%s\t1\tdocs/user-guide.md shows no example of /sparkle:%s\n' "$rel" "$name" >> "$WORK/findings"
  fi
done

# Counts per (check, file).
awk -F'\t' '{ c[$1 "\t" $2]++ } END { for (k in c) print k "\t" c[k] }' "$WORK/findings" | sort > "$WORK/counts"

if [ "$WRITE" = 1 ]; then
  { printf '# check\tfile\tcount  -  scripts/docs-style-check.sh, today'"'"'s findings. Rewrite with --write-baseline after a doc gets better.\n'
    cat "$WORK/counts"; } > "$BASELINE" || die "cannot write $BASELINE"
  printf 'docs-style-check: wrote %s (%s rows)\n' "${BASELINE#"$ROOT"/}" "$(wc -l < "$WORK/counts" | tr -d ' ')"
  exit 0
fi

# Baseline rows: check, file, count. A missing file means every finding is over.
if [ -f "$BASELINE" ]; then
  sed -e 's/\r$//' -e '/^#/d' -e '/^[[:space:]]*$/d' "$BASELINE" | sort > "$WORK/base"
else
  : > "$WORK/base"
fi

# over = findings above the baseline row; one line per (check, file) that is over.
awk -F'\t' '
  FILENAME == ARGV[1] { b[$1 "\t" $2] = $3; next }
  { k = $1 "\t" $2; if ($3 > (k in b ? b[k] : 0)) print $1 "\t" $2 "\t" $3 "\t" (k in b ? b[k] : 0) }
' "$WORK/base" "$WORK/counts" > "$WORK/over"

total=$(wc -l < "$WORK/findings" | tr -d ' ')
nover=$(wc -l < "$WORK/over" | tr -d ' ')
nfiles=$(wc -l < "$WORK/files" | tr -d ' ')
printf 'docs-style-check: %s findings in %s docs, %s over baseline\n' "$total" "$nfiles" "$nover"

blocked=0
while IFS=$'\t' read -r chk file cnt base; do
  [ -n "$chk" ] || continue
  tag="advise"
  case " $BLOCKING " in *" $chk "*) tag="BLOCK"; blocked=1 ;; esac
  printf '%s  %s  %s  %s findings (baseline %s)\n' "$tag" "$chk" "$file" "$cnt" "$base"
  awk -F'\t' -v c="$chk" -v f="$file" '$1 == c && $2 == f { printf "  %s:%s: [%s] %s\n", $2, $3, $1, $4 }' "$WORK/findings"
done < "$WORK/over"

if [ "$VERBOSE" = 1 ]; then
  awk -F'\t' '{ printf "%s:%s: [%s] %s\n", $2, $3, $1, $4 }' "$WORK/findings" | sort
fi

if [ "$blocked" = 1 ]; then
  printf 'docs-style-check: a blocking check is over baseline\n'
  exit 1
fi
exit 0
