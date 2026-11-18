#!/usr/bin/env bash
# The measuring half of /sparkle:docs-review: reads a project's docs and prints what a script can
# know about them, one fact per line. It is a reading, not a gate: exit 0 whenever it measured, 2 on
# a usage or setup error, never 1 (a --coverage run is the one exception, below).
#
# WHAT IT READS. The docs: tracked *.md, *.mdx and *.rst files, minus any path with a part named
# node_modules, vendor, third_party, dist, build, target, fixtures, testdata, __snapshots__ or
# .sparkle. --scope limits the docs to one path, a folder or a glob (the `loaded:` lines are not
# limited). Prose only: fenced code blocks are not read.
#
# THE PROJECT'S OWN RULES, NOT SPARKLE'S. A doc's role (forward: it holds open work; history: it
# holds what is done; router: it points elsewhere; other) comes from --role <role>=<glob>, which the
# session fills from what the project's own CLAUDE.md or contributing doc declares. A doc no --role
# names gets a role from its file name: ROADMAP, TODO, PLAN*, BACKLOG are forward; CHANGELOG,
# HISTORY, RELEASES, NEWS are history; INDEX, SUMMARY, MEMORY are router. Each `doc:` line says
# which (`flag` or `name`).
#
# THE LINES (one fact each; the contract is context/docs-review/ and the file that calls this):
#   scan:        the root and the scope; the last line is the totals (the PR body carries it)
#   doc:         every doc, its bytes, its role and where the role came from, largest first
#   loaded:      the files a session loads every session (CLAUDE.md, CLAUDE.local.md, AGENTS.md,
#                .cursorrules, MEMORY.md, .sparkle/profile.md, .sparkle/agent-rules-index.md), only
#                those that exist, at the root
#   overlap:     a run of 14 or more words two different docs share (first 50 shown)
#   status:      in a forward doc: [x], DONE, MERGED or "built <date>"
#   count:       a stated count ("17 agents:") that differs from the list or table right after it (the
#                line must end in a colon; time and size units such as "30 seconds" are not counts)
#   index:       an entry of a router doc over INDEX_LIMIT characters
#   snapshot:    a doc that says of itself that it is dated or stale
#   unresolved:  a reference that does not resolve, passed through from doc-accuracy.sh --all
#   refs:        their total, or `not covered` (doc-accuracy.sh needs bash 4, jq for script
#                references, and a git repository)
#   refs-scope:  how many docs doc-accuracy.sh reads (README, CONTRIBUTING and docs/ only)
#   drift:       with --drift: open, fixed and dismissed entries of a doc-drift.md
# References come from scripts/doc-accuracy.sh and nowhere else: this script has no second
# reference parser.
#
# --coverage <report> checks a review report against the docs this scan lists: every doc must be
# in the report's `## Checked` or `## Not checked` list exactly once. The `missing` lines are the
# subtraction (what was not read is worked out, never typed). Exit 0 PASS, 1 FAIL, 2 usage.
#
# WHAT IT CANNOT KNOW. A count, an overlap or a status mark is a hint a reader confirms: a table of
# 4 rows after "17 agents:" is wrong only if the rows were meant to be the agents. A claim that is
# wrong against the code is not found here at all; the docs-review agent reads those. Words, lines
# and characters are counted on bytes (LC_ALL=C), so a non-ASCII letter ends a word and counts as
# its bytes. A path with a tab or a newline in it is not read. Bash and awk only, and bash 3.2
# safe: the scan itself uses no bash 4 feature (doc-accuracy.sh does, and says so on its refs line).
#
# It writes nothing outside its own temp files, and has no flag that changes a verdict.
#
# Usage:
#   docs-review-scan.sh [--root <dir>] [--scope <path-or-glob>] [--drift <doc-drift-file>]
#                       [--role <forward|history|router>=<glob>]...
#   docs-review-scan.sh --coverage <report> [--root <dir>] [--scope <path-or-glob>]

set -uo pipefail

INDEX_LIMIT=1200
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)

USAGE="usage: docs-review-scan.sh [--root <dir>] [--scope <path-or-glob>] [--drift <file>] [--role <forward|history|router>=<glob>]...
       docs-review-scan.sh --coverage <report> [--root <dir>] [--scope <path-or-glob>]"
die() { printf 'docs-review-scan: %s\n' "$1" >&2; exit 2; }

ROOT="" SCOPE="" DRIFT="" COVERAGE="" ROLE_SPECS="" HAVE_COVERAGE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --root) [ $# -ge 2 ] && [ -n "$2" ] || die "--root takes a folder"; ROOT="$2"; shift 2 ;;
    --scope) [ $# -ge 2 ] && [ -n "$2" ] || die "--scope takes a path or a glob"; SCOPE="$2"; shift 2 ;;
    --drift) [ $# -ge 2 ] && [ -n "$2" ] || die "--drift takes a file"; DRIFT="$2"; shift 2 ;;
    --role)
      [ $# -ge 2 ] || die "--role takes <forward|history|router>=<glob>"
      case "$2" in
        forward=?*|history=?*|router=?*) ROLE_SPECS="${ROLE_SPECS}${ROLE_SPECS:+
}$2" ;;
        *) die "--role takes <forward|history|router>=<glob>, not '$2'" ;;
      esac
      shift 2 ;;
    --coverage) [ $# -ge 2 ] && [ -n "$2" ] || die "--coverage takes a report file"; COVERAGE="$2"; HAVE_COVERAGE=1; shift 2 ;;
    *) die "unknown argument '$1' — it has no override flag
$USAGE" ;;
  esac
done
if [ "$HAVE_COVERAGE" = 1 ]; then
  [ -z "$DRIFT" ] && [ -z "$ROLE_SPECS" ] || die "--coverage takes only --root and --scope
$USAGE"
  [ -f "$COVERAGE" ] || die "no such report: $COVERAGE"
  grep -q '[^[:space:]]' "$COVERAGE" || die "the report is empty: $COVERAGE"
fi
if [ -n "$DRIFT" ]; then
  [ -f "$DRIFT" ] && [ -r "$DRIFT" ] || die "no such doc-drift file: $DRIFT"
fi

[ -n "$ROOT" ] || ROOT=$(pwd)
[ -d "$ROOT" ] || die "not a directory: $ROOT"
ROOT=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || die "not a git work tree: $ROOT"

# The scope, relative to the root.
SCOPE_SHOWN="${SCOPE:-all}"
if [ -n "$SCOPE" ]; then
  case "$SCOPE" in "$ROOT"/*) SCOPE="${SCOPE#"$ROOT"/}" ;; esac
  while :; do
    case "$SCOPE" in ./*) SCOPE="${SCOPE#./}" ;; */) SCOPE="${SCOPE%/}" ;; *) break ;; esac
  done
fi

T=$(mktemp -d "${TMPDIR:-/tmp}/docs-review-scan.XXXXXX") || die "cannot make a temp folder"
trap 'rm -f "$T"/*; rmdir "$T" 2>/dev/null' EXIT

# --- the docs -----------------------------------------------------------------------------------
git -C "$ROOT" -c core.quotepath=off ls-files > "$T/tracked" 2>/dev/null || die "git ls-files failed in $ROOT"
while IFS= read -r p; do
  [ -n "$p" ] || continue
  case "$p" in *.[mM][dD]|*.[mM][dD][xX]|*.[rR][sS][tT]) ;; *) continue ;; esac
  case "/$p" in
    */node_modules/*|*/vendor/*|*/third_party/*|*/dist/*|*/build/*|*/target/*|*/fixtures/*|*/testdata/*|*/__snapshots__/*|*/.sparkle/*) continue ;;
  esac
  [ -f "$ROOT/$p" ] || continue
  if [ -n "$SCOPE" ]; then
    hit=0
    case "$p" in "$SCOPE"|"$SCOPE"/*) hit=1 ;; esac
    if [ "$hit" = 0 ]; then
      # shellcheck disable=SC2254  # the scope is a glob on purpose
      case "$p" in $SCOPE) hit=1 ;; esac
    fi
    [ "$hit" = 1 ] || continue
  fi
  printf '%s\n' "$p"
done < "$T/tracked" | LC_ALL=C sort -u > "$T/paths"

# --- --coverage ---------------------------------------------------------------------------------
if [ "$HAVE_COVERAGE" = 1 ]; then
  # shellcheck disable=SC2016  # an awk program, not a shell string
  COVER_AWK='
BEGIN { FS = "\n" }
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
FILENAME == ARGV[1] { if ($0 != "") { docs[$0] = 1; nd++ } next }
{ sub(/\r$/, "") }
$0 ~ /^#+[ \t]/ {
  h = $0; match(h, /^#+/); lvl = RLENGTH
  sub(/^#+[ \t]+/, "", h); sub(/[ \t]+#*[ \t]*$/, "", h); h = tolower(trim(h))
  if (lvl <= 2) sec = (h == "checked") ? "c" : (h == "not checked") ? "n" : ""
  next
}
sec != "" && $0 ~ /^[ \t]*[-*+][ \t]+/ {
  item = $0; sub(/^[ \t]*[-*+][ \t]+/, "", item)
  if (substr(item, 1, 1) == "`") { sub(/^`/, "", item); i = index(item, "`"); if (i) item = substr(item, 1, i - 1) }
  else { i = index(item, " — "); if (i) item = substr(item, 1, i - 1) }
  item = trim(item); sub(/^\.\//, "", item)
  if (item == "") next
  if (sec == "c") nc++; else nn++
  cnt[item]++
  if (cnt[item] == 1) order[++no] = item
  next
}
END {
  problems = 0
  for (p in docs) if (!(p in cnt)) { printf "1\t%s\tcoverage: missing %s\n", p, p; problems++ }
  for (i = 1; i <= no; i++) {
    p = order[i]
    if (cnt[p] > 1) { printf "2\t%s\tcoverage: twice %s\n", p, p; problems++ }
    if (!(p in docs)) { printf "3\t%s\tcoverage: unknown %s\n", p, p; problems++ }
  }
  printf "0\t\tcoverage: %d doc(s) scanned, %d checked, %d not checked\n", nd, nc, nn
  printf "9\t\t%d\n", problems
}'
  LC_ALL=C awk "$COVER_AWK" "$T/paths" "$COVERAGE" | LC_ALL=C sort -t "$(printf '\t')" -k1,1n -k2,2 > "$T/cover" ||
    die "the report could not be read"
  PROBLEMS=$(awk -F '\t' '$1 == 9 { print $3 }' "$T/cover")
  awk -F '\t' '$1 != 9 { print $3 }' "$T/cover"
  if [ "${PROBLEMS:-0}" -eq 0 ]; then echo "coverage: PASS"; exit 0; fi
  echo "coverage: FAIL ($PROBLEMS problem(s))"
  exit 1
fi

# --- sizes and roles ----------------------------------------------------------------------------
: > "$T/wc"
if [ -s "$T/paths" ]; then
  ( cd "$ROOT" && tr '\n' '\0' < "$T/paths" | xargs -0 wc -c ) > "$T/wc" 2>/dev/null || die "wc failed in $ROOT"
fi

: > "$T/roles"
while IFS= read -r p; do
  role="" src=name
  if [ -n "$ROLE_SPECS" ]; then
    base="${p##*/}"
    while IFS= read -r spec; do
      [ -n "$spec" ] || continue
      r="${spec%%=*}" g="${spec#*=}"
      # shellcheck disable=SC2254  # a role glob is a glob on purpose
      case "$p" in $g) role="$r"; break ;; esac
      # shellcheck disable=SC2254
      case "$base" in $g) role="$r"; break ;; esac
    done <<< "$ROLE_SPECS"
    [ -z "$role" ] || src=flag
  fi
  printf '%s\037%s\037%s\n' "$p" "$role" "$src"
done < "$T/paths" > "$T/roles"

# --- one awk pass over every doc ------------------------------------------------------------------
FENCE_AWK=$(cat "$HERE/lib/md-fence.awk")$'\n'

# shellcheck disable=SC2016  # an awk program, not a shell string
SCAN_AWK='
function indent(s) { return match(s, /[^ ]/) ? RSTART - 1 : length(s) }
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function blank(s) { return s ~ /^[ \t]*$/ }
function is_item(s) { return s ~ /^ *([-*+]|[0-9]+[.)])[ \t]/ }
function is_row(s) { return s ~ /^ *\|/ }
function is_heading(s) { return s ~ /^ ? ? ?#+([ \t]|$)/ }
function is_sep(s) { return index(s, "|") && index(s, "-") && s ~ /^ *\|? *:?-+:? *(\| *:?-+:? *)*\|? *$/ }
function inferred(path,   b, stem) {
  b = path; sub(/^.*\//, "", b); b = tolower(b); stem = b; sub(/\.[^.]*$/, "", stem)
  if (stem ~ /^(roadmap|todo|backlog)$/ || stem ~ /^plan/) return "forward"
  if (stem ~ /^(changelog|history|releases|news)$/) return "history"
  if (stem ~ /^(index|summary|memory)$/) return "router"
  return "other"
}
function clean(t) {
  t = tolower(t)
  sub(/^[*_(\[`"\047~]+/, "", t)
  sub(/[*_)\]`"\047~,:;.!?]+$/, "", t)
  return t
}
# The first number in a line ("17 agents", "the ten slash commands"): CN its value, CNOUN the words
# from after it to the first plural word within three words. 1 when there is one.
function claim(s,   nt, tk, i, c, j, w, noun) {
  nt = split(s, tk, /[ \t]+/)
  for (i = 1; i <= nt; i++) {
    c = clean(tk[i])
    if (c ~ /^[0-9][0-9]?[0-9]?$/) CN = c + 0
    else if (c in nw) CN = nw[c]
    else continue
    noun = ""
    for (j = i + 1; j <= i + 3 && j <= nt; j++) {
      w = clean(tk[j])
      if (w !~ /^[a-z][a-z-]*$/ || (w in stop)) return 0
      noun = (noun == "") ? w : noun " " w
      if (w ~ /^(seconds|minutes|hours|days|weeks|months|years|times|bytes|tokens|characters|words|percent)$/) return 0
      if (length(w) >= 3 && w ~ /s$/ && w !~ /ss$/) { CNOUN = noun; return 1 }
    }
    return 0   # only the first number in a line is a claim
  }
  return 0
}
# The items of the list that starts at line j, or the data rows of the table that starts there; 0
# when none starts there.
function block_count(j,   i0, m, k, t, ind) {
  if (j > n || skip[j]) return 0
  if (is_row(txt[j]) && j + 1 <= n && is_sep(txt[j + 1])) {
    m = 0
    for (k = j + 2; k <= n; k++) {
      if (skip[k] || blank(txt[k]) || index(txt[k], "|") == 0) break
      m++
    }
    return m
  }
  if (!is_item(txt[j])) return 0
  i0 = indent(txt[j]); m = 0
  for (k = j; k <= n; k++) {
    if (skip[k]) break
    t = txt[k]
    if (blank(t)) continue
    ind = indent(t)
    if (is_item(t) && ind == i0) { m++; continue }
    if (ind > i0) continue
    break
  }
  return m
}
function flush(   nm) {
  if (runlen > 0) {
    nov++
    if (nov <= 50) printf "overlap: %s:%d %s:%d %d words\n", dpath[run_bd], run_la, path, run_lb, runlen > (od "/overlap")
  }
  runlen = 0
}
BEGIN {
  FS = "\037"
  split("two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen twenty", nwl, " ")
  for (i = 1; i <= 19; i++) nw[nwl[i]] = i + 1
  nw["thirty"] = 30; nw["forty"] = 40; nw["fifty"] = 50; nw["sixty"] = 60; nw["seventy"] = 70; nw["eighty"] = 80; nw["ninety"] = 90
  split("this his its has was is as us plus does always across less unless thus versus various perhaps", sw, " ")
  for (i in sw) stop[sw[i]] = 1
  split("dated snapshot|snapshot as of|this snapshot|point-in-time|figures are stale|figures may be stale|numbers are stale|numbers may be stale|may be out of date|may be outdated|is out of date|are out of date|not kept up to date|not kept current|no longer maintained|as of this writing|at the time of writing", snap, "|")
  nsnap = 0; for (i in snap) nsnap++
  while ((getline ln < sizes) > 0) {
    if (match(ln, /^ *[0-9]+ /)) { b = substr(ln, RSTART, RLENGTH); gsub(/ /, "", b); sz[substr(ln, RLENGTH + 1)] = b + 0 }
  }
  close(sizes)
  while ((getline ln < roles) > 0) { split(ln, rf, "\037"); rrole[rf[1]] = rf[2]; rsrc[rf[1]] = rf[3] }
  close(roles)
}
{
  path = $1; if (path == "") next
  d++; dpath[d] = path
  role = rrole[path]; src = rsrc[path]
  if (role == "") { role = inferred(path); src = "name" }
  bytes = sz[path] + 0; nb += bytes
  printf "%s\t%s\tdoc: %s %d %s %s\n", bytes, path, path, bytes, role, src > (od "/doc")

  n = 0; infence = 0
  while ((getline line < path) > 0) {
    n++; sub(/\r$/, "", line)
    while (line ~ /^ *\t/) sub(/\t/, "    ", line)
    txt[n] = line; skip[n] = 0
    if (infence) { skip[n] = 1; if (fence_closes(line, 3)) infence = 0; continue }
    if (fence_opens(line, 3)) { infence = 1; skip[n] = 1 }
  }
  close(path)

  # words, for the overlap
  nw_ = 0
  for (k = 1; k <= n; k++) {
    if (skip[k]) continue
    s = txt[k]
    gsub(/\]\([^)]*\)/, "]", s); gsub(/<[^>]*>/, " ", s)
    s = tolower(s); gsub(/[^a-z0-9]+/, " ", s)
    m = split(s, parts, " ")
    for (i = 1; i <= m; i++) { nw_++; w_[nw_] = parts[i]; wl_[nw_] = k }
  }
  runlen = 0
  for (i = 1; i + 13 <= nw_; i++) {
    key = w_[i]
    for (j = 1; j < 14; j++) key = key " " w_[i + j]
    if (key in seen) {
      split(seen[key], sv, "\034")
      if (sv[1] != d) {
        if (runlen > 0 && sv[1] == run_bd && sv[2] == run_last + 1) { runlen++; run_last = sv[2] + 0 }
        else { flush(); run_bd = sv[1] + 0; run_la = sv[3]; run_lb = wl_[i]; run_last = sv[2] + 0; runlen = 14 }
      } else flush()
    } else {
      flush()
      seen[key] = d "\034" i "\034" wl_[i]
    }
  }
  flush()

  # status marks in a forward doc
  if (role == "forward") {
    for (k = 1; k <= n; k++) {
      if (skip[k]) continue
      s = txt[k]; low = tolower(s)
      if (index(low, "[x]")) { nst++; printf "status: %s:%d [x]\n", path, k > (od "/status") }
      if (s ~ /(^|[^A-Za-z0-9_])DONE($|[^A-Za-z0-9_])/) { nst++; printf "status: %s:%d DONE\n", path, k > (od "/status") }
      if (s ~ /(^|[^A-Za-z0-9_])MERGED($|[^A-Za-z0-9_])/) { nst++; printf "status: %s:%d MERGED\n", path, k > (od "/status") }
      if (match(low, /built [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/)) { nst++; printf "status: %s:%d %s\n", path, k, substr(low, RSTART, RLENGTH) > (od "/status") }
    }
  }

  # a stated count against the list or table right after it
  for (k = 1; k < n; k++) {
    s = txt[k]
    if (skip[k] || blank(s) || is_heading(s) || is_item(s) || is_row(s) || s ~ /^ *>/) continue
    # The line introduces a list or table only when it ends in a colon.
    if (s !~ /:[*_ \t]*$/) continue
    jb = k + 1
    if (blank(txt[jb])) jb = k + 2
    if (!claim(s)) continue
    mc = block_count(jb)
    if (mc > 0 && mc != CN) { ncn++; printf "count: %s:%d says %d %s, found %d\n", path, k, CN, CNOUN, mc > (od "/count") }
  }

  # an over-long entry of a router doc
  if (role == "router") {
    k = 1
    while (k <= n) {
      if (skip[k] || blank(txt[k]) || is_heading(txt[k]) || is_sep(txt[k])) { k++; continue }
      st = k; s = trim(txt[k]); k++
      if (!is_row(txt[st])) {
        while (k <= n && !skip[k] && !blank(txt[k]) && !is_heading(txt[k]) && !is_item(txt[k]) && !is_row(txt[k])) { s = s " " trim(txt[k]); k++ }
      }
      if (length(s) > limit) { nix++; printf "index: %s:%d %d chars\n", path, st, length(s) > (od "/index") }
    }
  }

  # a doc that says of itself that it is dated or stale
  for (k = 1; k <= n; k++) {
    if (skip[k]) continue
    low = tolower(txt[k])
    for (i = 1; i <= nsnap; i++) {
      if (index(low, snap[i])) { nsn++; printf "snapshot: %s:%d %s\n", path, k, snap[i] > (od "/snapshot") }
    }
  }
}
END {
  printf "%d %d %d %d %d %d %d\n", d, nb, nov, nst, ncn, nix, nsn > (od "/meta")
  if (nov > 50) printf "overlap: ... and %d more\n", nov - 50 > (od "/overlap")
  close(od "/doc"); close(od "/overlap"); close(od "/status"); close(od "/count"); close(od "/index"); close(od "/snapshot"); close(od "/meta")
}'
for f in doc overlap status count index snapshot; do : > "$T/$f"; done
( cd "$ROOT" && LC_ALL=C awk -v od="$T" -v sizes="$T/wc" -v roles="$T/roles" -v limit="$INDEX_LIMIT" "$FENCE_AWK$SCAN_AWK" "$T/paths" ) ||
  die "the docs could not be read (awk failed)"
# An empty doc list: awk read no record, so the END block still ran and wrote the meta line.
[ -s "$T/meta" ] || echo "0 0 0 0 0 0 0" > "$T/meta"
read -r N_DOCS N_BYTES N_OVL N_ST N_CN N_IX N_SN < "$T/meta"

# --- what is loaded every session ---------------------------------------------------------------
LOADED_N=0 LOADED_B=0
: > "$T/loaded"
for f in CLAUDE.md CLAUDE.local.md AGENTS.md .cursorrules MEMORY.md .sparkle/profile.md .sparkle/agent-rules-index.md; do
  [ -f "$ROOT/$f" ] || continue
  b=$(wc -c < "$ROOT/$f" | tr -d ' \t')
  printf 'loaded: %s %s\n' "$f" "$b" >> "$T/loaded"
  LOADED_N=$((LOADED_N + 1)); LOADED_B=$((LOADED_B + b))
done

# --- references: doc-accuracy.sh --all and nothing else ---------------------------------------
# shellcheck disable=SC2016  # an awk program, not a shell string
REFS_AWK='
BEGIN { FS = "\n" }
FILENAME == ARGV[1] { if ($0 != "") { scanned[$0] = 1 } next }
/^unresolved: / {
  d = substr($0, 13); sub(/:[0-9]+: .*$/, "", d)
  if (d in scanned) { n++; print }
}
END { printf "%d\n", n > (od "/refs-n") }'
REFS_COVERED=1 REFS_WHY="" N_REFS=0
: > "$T/refs-lines"
RA_OUT=$(bash "$HERE/doc-accuracy.sh" --all "$ROOT" 2>&1); RA_RC=$?
RA_LAST=$(printf '%s\n' "$RA_OUT" | awk 'NF { l = $0 } END { print l }')
case "$RA_LAST" in
  "docs: not covered — "*) REFS_COVERED=0; REFS_WHY="${RA_LAST#docs: not covered — }" ;;
  "docs: "*) ;;
  *) REFS_COVERED=0
     REFS_WHY=$(printf '%s\n' "$RA_OUT" | awk 'NF { sub(/^doc-accuracy: /, "doc-accuracy.sh "); print; exit }')
     [ -n "$REFS_WHY" ] || REFS_WHY="doc-accuracy.sh gave no reading (exit $RA_RC)" ;;
esac
if [ "$REFS_COVERED" = 1 ]; then
  printf '%s\n' "$RA_OUT" | awk -v od="$T" "$REFS_AWK" "$T/paths" - > "$T/refs-lines"
  N_REFS=$(cat "$T/refs-n" 2>/dev/null || echo 0)
fi

# How many of the scanned docs doc-accuracy.sh reads. This mirrors its in_scope(): README and
# CONTRIBUTING anywhere; everything else under a top-level docs/ or doc/; never a CHANGELOG or a
# ROADMAP. A test holds it equal to doc-accuracy.sh's own `docs_checked:` count.
# shellcheck disable=SC2016  # an awk program, not a shell string
K_AWK='
{
  p = $0; b = p; sub(/^.*\//, "", b); lb = tolower(b)
  if (lb !~ /\.(md|markdown)$/) next
  if (lb ~ /^(readme|contributing)\.(md|markdown)$/) { k++; next }
  if (lb ~ /^(changelog|roadmap)\.(md|markdown)$/) next
  if (p ~ /^(docs|doc)\//) k++
}
END { print k + 0 }'
K_DOCS=$(awk "$K_AWK" "$T/paths")

# --- the doc-drift file -------------------------------------------------------------------------
DRIFT_LINE=""
if [ -n "$DRIFT" ]; then
  # shellcheck disable=SC2016  # an awk program, not a shell string
  DRIFT_AWK='
function close_entry() { if (cur && !marked) open++; cur = 0; marked = 0 }
{ sub(/\r$/, "") }
/^## / { close_entry(); sec = ($0 ~ /^## Why it matters[ \t]*$/); next }
sec && /^ ?[-*+][ \t]/ { close_entry(); cur = 1; next }
sec && cur { t = $0; sub(/^[ \t]+/, "", t)
  if (t ~ /^dismissed:/) { if (!marked) { marked = 1; if (t ~ /^dismissed: fixed by \/sparkle:docs-review/) fixed++; else dism++ } }
}
END { close_entry(); printf "drift: %d open, %d fixed, %d dismissed\n", open, fixed, dism }'
  DRIFT_LINE=$(awk "$DRIFT_AWK" "$DRIFT")
fi

# --- the output ---------------------------------------------------------------------------------
printf 'scan: root %s scope %s\n' "$ROOT" "$SCOPE_SHOWN"
LC_ALL=C sort -t "$(printf '\t')" -k1,1nr -k2,2 "$T/doc" | cut -f3-
printf 'docs: %s doc(s), %s byte(s)\n' "$N_DOCS" "$N_BYTES"
cat "$T/loaded"
printf 'loaded-total: %s file(s), %s byte(s)\n' "$LOADED_N" "$LOADED_B"
cat "$T/overlap" "$T/status" "$T/count" "$T/index" "$T/snapshot" "$T/refs-lines"
if [ "$REFS_COVERED" = 1 ]; then
  printf 'refs: %s unresolved reference(s) in %s doc(s)\n' "$N_REFS" "$K_DOCS"
else
  printf 'refs: not covered — %s\n' "$REFS_WHY"
fi
printf 'refs-scope: %s of %s doc(s)\n' "$K_DOCS" "$N_DOCS"
[ -z "$DRIFT_LINE" ] || printf '%s\n' "$DRIFT_LINE"
TOTAL=$((N_OVL + N_ST + N_CN + N_IX + N_SN + N_REFS))
printf 'scan: %s finding(s) (overlap %s, status %s, count %s, index %s, snapshot %s, refs %s)\n' \
  "$TOTAL" "$N_OVL" "$N_ST" "$N_CN" "$N_IX" "$N_SN" "$N_REFS"
exit 0
