#!/usr/bin/env bash
# Does the standards agent's report agree with itself? (ROADMAP.md Phase 87 Wave 3a;
# docs/quality-programme-design.md § The standards report is kept and § The standards report check.)
#
# hooks/dispatch-record.sh keeps the build-standards-agent's report at
# <git common dir>/sparkle-reports/<slug>/<agentId>.md and logs `report=<agentId>` beside the
# `lenses=` field of the dispatch (docs/quality-programme-design.md § The standards report is kept). Each finding opens with one heading line,
# `### <Severity> · <tag> · <location> — <title>`, and the report's `Lens results:` line gives
# one value per lens the prompt carried. On the Item 7b small-cli run the agent wrote
# `documentation_accuracy: pass` under a lens it had filed a Major against, and nothing
# compared the two. This script compares them. It reads the LAST standards dispatch of the
# phase, the one whose verdict stands, as commit-guard's `lenses-delivered` check does.
#
# Usage:
#   standards-report-check.sh <worktree> <slug> [<ref>]
#     <worktree>  the checkout the phase is built in (its own worktree, on a task that drops spec too)
#     <slug>      the task's slug
#     <ref>       the phase commit (scripts/commit-guard.sh's `report-agrees` check passes it): its files are its diff
#                 against its first parent, and the phase began at that parent's committer time.
#                 Left out (build's standards check, before the commit): the files changed since HEAD,
#                 tracked or untracked, and the phase began at HEAD's committer time.
#
# Which lenses were loaded is what the dispatch carried: the ids in the log's `lenses=` field,
# which the hook re-hashed from the prompt that was sent (docs/quality-programme-design.md § The lenses are pasted). A lens's mode is not in the log,
# so it is recomputed with scripts/quality-lenses.sh, run from <worktree> as commit-guard's `lenses-delivered` check runs it (a mode
# is the effective topology's, whatever the files), over the metadata branch's quality.md, not the
# working tree's (CR-1; a project with no origin remote reads the working tree's). A carried lens the loader lists as off or
# n/a, or not at all, has no mode to judge it by, and fails closed.
#
# Rules (any one fails it; all are reported):
#   readable       a standards dispatch is logged for <slug> in the phase, it kept a report, the
#                  report is there and not empty, and every carried lens has a mode. Fails closed.
#                  A background dispatch is logged, and its report filed, when the agent finishes
#                  (hooks/dispatch-record.sh); one still running fails, named as launched.
#   parse          exactly one `Lens results: {key: value, ...}` line; each value is `pass`,
#                  `blocking-<N>` (N at least 1), a whole number or `n/a`; no key twice.
#   heading        a heading line (`##` to `######`) that looks like a finding matches
#                  ^### (Blocker|Major|Minor) · ([a-z0-9-]+) · ([^ ]+) — (.+)$ exactly. It looks
#                  like one when its first word is Blocker, Major or Minor (any case), or when it
#                  carries ` · ` and its first word is Critical, High, Medium or Low, or its second
#                  field is a carried lens, `agent-rules` or `other`. Only `### ` with those three
#                  words used to count, so `#### Blocker · code-security · …` (the depth the
#                  agent file's categorize step drew severities at) and `### Critical · …` were not findings at
#                  all, and a Blocker filed that way passed beside `pass` (bug hunt 2026-11-07,
#                  BUG-274). The first word is the first run of letters: whatever comes before
#                  it (bold marks, a list number, an emoji) is passed over, so `### 1. Blocker:`
#                  and `### 🔴 Blocker —` are findings too (bug hunt 2026-11-13, BUG-344).
#   tag            a finding's tag is a lens the dispatch carried, `agent-rules` or `other`.
#   keys           a key for every carried lens (its id with `-` as `_`), and none other.
#   enforce        an enforce lens gives `pass` (no Blocker carries its tag) or `blocking-<N>`
#                  (N Blockers do).
#   advise         an advise lens has no Blocker, and gives the number of findings carrying its
#                  tag, of any severity.
#   count          readability-complexity, code-smells, process-integrity and naming-glossary
#                  give that number in either mode. observability may be `n/a` (no service code)
#                  and naming-glossary `n/a` (no glossary built; an off mode never loads its lens),
#                  only with no finding carrying the tag.
#   naming         where the metadata branch has a glossary and the naming lens was carried, this
#                  script runs scripts/glossary-lint.sh over the phase's files (less .sparkle/ and
#                  files that are gone) as scripts/quality-evidence.sh does (docs/quality-programme-design.md § Naming-glossary is read from the script): at least that
#                  many RENAMEs must be findings tagged naming-glossary, and `n/a` is refused. An
#                  agent that skipped the lens's glossary check no longer passes (the known gap in docs/quality-programme-design.md § Naming-glossary is read from the script).
#   reads          every file of the phase that can be read as text was opened by the agent with
#                  its Read tool. The hook lists what the agent opened from the agent's own
#                  transcript when it stops (hooks/dispatch-record.sh, WHAT THE STANDARDS AGENT
#                  READ) and files the list beside the report as <agentId>.reads. Only a Read of
#                  the file counts: a Grep, a Glob or a `cat` over it does not, and nor does a
#                  Read that failed. Left out: files under .sparkle/, files the phase deleted, and
#                  binary files (a NUL byte in the first 8000, as git decides). No list on record
#                  fails closed. Run log item 21: the agent read 2 of 9 files and returned PASS.
# The free-text summary ("Major Changes: 1") is not a record and is not read (docs/quality-programme-design.md § The standards report check).
#
# Bash 3.2 itself, but the loader needs bash 4: under an older bash it exits 2 and the `readable` check fails.
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = the report agrees with itself, 1 = it does not (each reason printed), 2 = usage/error.

set -o pipefail

die() { printf 'standards-report-check: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/lens-block.sh
. "$SCRIPT_DIR/lib/lens-block.sh"
# shellcheck source=lib/metadata-branch.sh
. "$SCRIPT_DIR/lib/metadata-branch.sh"
# shellcheck source=lib/task-records.sh
. "$SCRIPT_DIR/lib/task-records.sh"

USAGE="usage: standards-report-check.sh <worktree> <slug> [<ref>]"
for a in "$@"; do case "$a" in -*) die "unknown flag $a -- this check has no flags ($USAGE)" ;; esac; done
[ $# -ge 2 ] && [ $# -le 3 ] || die "$USAGE"
WT="$1" SLUG="$2" REF="${3:-}"
case "$SLUG" in ""|*[!a-z0-9-]*) die "not a slug: '$SLUG'" ;; esac
git -C "$WT" rev-parse --git-dir >/dev/null 2>&1 || die "not a git checkout: $WT"
if [ -n "$REF" ]; then
  git -C "$WT" rev-parse --verify --quiet "$REF^{commit}" >/dev/null || die "cannot read commit $REF in $WT"
fi

COMMON=$(git -C "$WT" rev-parse --git-common-dir 2>/dev/null) || die "no git common dir for $WT"
case "$COMMON" in /*|[A-Za-z]:*) ;; *) COMMON="$WT/$COMMON" ;; esac
LOG="$COMMON/sparkle-dispatches.log"

TMPD=$(mktemp -d "${TMPDIR:-/tmp}/standards-report-check.XXXXXX") || die "cannot make a temp dir"
trap 'rm -f "$TMPD"/* 2>/dev/null; rmdir "$TMPD" 2>/dev/null' EXIT

fail=0; reasons=""
add_fail() { fail=1; reasons="$reasons
  - $1"; }
finish() {
  printf 'standards-report-check: %s%s\n' "$SLUG" "${REPORT_ID:+ report $REPORT_ID}"
  if [ "$fail" -eq 1 ]; then
    tr_log_check_failure standards-report-check "$WT" "$reasons" "$SLUG"
    echo "VERDICT: FAIL"
    printf '%s\n' "$reasons" | sed '/^$/d'
    exit 1
  fi
  echo "VERDICT: PASS"
  exit 0
}

# The phase's start and its files, as commit-guard reads them for <ref>, or as the phase stands
# before its commit.
if [ -n "$REF" ]; then
  SINCE=$(git -C "$WT" log -1 --format=%ct "$REF^1" 2>/dev/null) || SINCE=0
  if git -C "$WT" rev-parse --verify --quiet "$REF^2" >/dev/null 2>&1; then
    git -C "$WT" -c core.quotepath=false diff-tree --no-commit-id --name-only -r -z "$REF^1" "$REF" > "$TMPD/files" 2>/dev/null
  else
    git -C "$WT" -c core.quotepath=false diff-tree --no-commit-id --name-only -r -z "$REF" > "$TMPD/files" 2>/dev/null
  fi
else
  SINCE=$(git -C "$WT" log -1 --format=%ct HEAD 2>/dev/null) || SINCE=0
  { git -C "$WT" diff -z --name-only HEAD 2>/dev/null
    git -C "$WT" ls-files -z --others --exclude-standard 2>/dev/null; } > "$TMPD/files"
fi
[ -n "$SINCE" ] || SINCE=0

REPORT_ID=""
if ! CARRIED=$(lens_last_standards "$LOG" "$SLUG" "$SINCE"); then
  PEND=$(dispatch_launched "$COMMON" build-standards-agent "$SLUG" | head -n 1)
  if [ -n "$PEND" ]; then
    add_fail "readable: a build-standards-agent dispatch was launched for $SLUG (agent $PEND) but its finish is not on record, so there is no report yet: wait for its completion notification, then run this check again"
  else
    add_fail "readable: no build-standards-agent dispatch is logged for $SLUG in this phase ($LOG), so there is no report to check"
  fi
  finish
fi
REPORT_ID=$(lens_last_report "$LOG" "$SLUG" "$SINCE")
if [ -z "$REPORT_ID" ]; then
  add_fail "readable: the last standards dispatch for $SLUG kept no report (its log line has no report= field): dispatch it again with a 'slug: $SLUG' line, so hooks/dispatch-record.sh can file the report when the agent finishes"
  finish
fi
case "$REPORT_ID" in *[!A-Za-z0-9_-]*) add_fail "readable: report id '$REPORT_ID' is not a file name"; finish ;; esac
REPORT="$COMMON/sparkle-reports/$SLUG/$REPORT_ID.md"
if [ ! -s "$REPORT" ]; then
  add_fail "readable: the report the hook kept for the last standards dispatch is missing or empty ($REPORT)"
  finish
fi

# reads: the files the agent opened. The phase's files that can be read as text: not under
# .sparkle/ (state, as the `naming` check leaves it out), still on disk (a deleted file has nothing to open) and
# not binary (git's own test: a NUL byte in the first 8000 bytes). "Opened" is a Read of the file
# in the agent's own transcript, listed by the hook when the agent stopped; a Grep, a Glob or a
# shell command over it does not count. No list on record fails closed; with no file to judge,
# there is nothing to have read.
sr_is_binary() {
  local total nonul
  total=$(head -c 8000 "$1" | wc -c)
  nonul=$(head -c 8000 "$1" | tr -d '\0' | wc -c)
  [ "$nonul" -lt "$total" ]
}
sr10_reads() {
  local f top_git top_wt a1 a2 nj=0 nu=0 unread="" READS="$COMMON/sparkle-reports/$SLUG/$REPORT_ID.reads"
  : > "$TMPD/judged"
  while IFS= read -r -d '' f; do
    [ -n "$f" ] || continue
    case "$f" in .sparkle/*) continue ;; esac
    [ -f "$WT/$f" ] || continue
    sr_is_binary "$WT/$f" && continue
    printf '%s\n' "$f" >> "$TMPD/judged"
  done < "$TMPD/files"
  [ -s "$TMPD/judged" ] || return 0
  if [ ! -f "$READS" ]; then
    add_fail "reads: nothing is on record of which files the standards agent opened (no $READS): the hook lists them from the agent's own transcript when it stops, so a dispatch with no transcript cannot show it read what it judged; dispatch the standards agent again"
    return 0
  fi
  top_git=$(git -C "$WT" rev-parse --show-toplevel 2>/dev/null) || top_git="$WT"
  top_wt=$(cd "$WT" 2>/dev/null && pwd) || top_wt="$WT"
  reads_norm_path < "$READS" > "$TMPD/reads-norm"
  while IFS= read -r f; do
    nj=$((nj + 1))
    a1=$(printf '%s/%s\n' "$top_git" "$f" | reads_norm_path)
    a2=$(printf '%s/%s\n' "$top_wt" "$f" | reads_norm_path)
    grep -Fxq -- "$a1" "$TMPD/reads-norm" && continue
    grep -Fxq -- "$a2" "$TMPD/reads-norm" && continue
    nu=$((nu + 1))
    [ "$nu" -gt 5 ] || unread="${unread:+$unread, }$f"
  done < "$TMPD/judged"
  [ "$nu" -gt 5 ] && unread="$unread (and $((nu - 5)) more)"
  [ "$nu" -eq 0 ] ||
    add_fail "reads: the standards agent opened $((nj - nu)) of this phase's $nj files and judged the rest without opening them; not opened: $unread. Only a Read of the file counts, not a Grep or a shell command: dispatch it again and have it Read each changed file"
}
sr10_reads

# The carried lenses and their modes: <id> TAB <mode>, one per carried lens. The modes are the
# metadata branch's quality.md (mb_base_quality), as commit-guard's `lenses-delivered` check and the Lenses block the
# session built (scripts/judged-quality.sh) read them, never the phase's own copy (bug hunt
# 2026-11-07, CR-1; 2026-11-13, BUG-520); with no origin remote, the working tree's.
QOPT=()
mb_base_quality "$WT" "$TMPD/base-quality.md"; rc=$?
case "$rc" in
  0) QOPT=(--quality "$TMPD/base-quality.md") ;;
  1) ;;
  *) add_fail "readable: $MB_WHY"; finish ;;
esac
LISTED=$(cd "$WT" && bash "$SCRIPT_DIR/quality-lenses.sh" ${QOPT[@]+"${QOPT[@]}"} 2>&1 < /dev/null); rc=$?
if [ "$rc" -ne 0 ]; then
  add_fail "readable: scripts/quality-lenses.sh could not give the lenses' modes (exit $rc: $(printf '%s\n' "$LISTED" | tr -d '\r' | tail -n 1 | cut -c1-160))"
  finish
fi
printf '%s\n' "$LISTED" | tr -d '\r' > "$TMPD/listed"
printf '%s' "$CARRIED" | tr ',' '\n' | awk -F: 'NF { print $1 }' > "$TMPD/carried-ids"
# Each awk below tells its two files apart by name, not by FNR == NR: that is also true on the
# second file when the first is empty, as the lens list is for a dispatch that carried no lens.
awk -F'\t' '
  FILENAME == ARGV[1] { id = $2; sub(/^.*\//, "", id); sub(/\.md$/, "", id)
              if (!(id in mode) || $1 == "load") mode[id] = $4; next }
  !($1 in done) { done[$1] = 1; m = ($1 in mode) ? mode[$1] : "unlisted"; sub(/[[:space:]].*$/, "", m); print $1 "\t" m }
' "$TMPD/listed" "$TMPD/carried-ids" > "$TMPD/lenses"

# The `naming` check's input: the RENAME count glossary-lint finds in the phase's files, or -1 when there is no
# glossary to read (and then naming-glossary may be n/a).
RENAMES=-1 NAMING_WHY=""
if grep -q '^naming-glossary	' "$TMPD/lenses"; then
  if mb=$(mb_name "$WT") && mbid=$(mb_commit "$WT" "$mb"); then
    # The lens's one setting is its mode (docs/quality-programme-design.md § One setting for naming): off never loads it, so the `naming` check never sees it.
    if git -C "$WT" show "$mbid:.sparkle/c4/c4-glossary.md" > "$TMPD/glossary" 2>/dev/null; then
      lint=()
      while IFS= read -r -d '' f; do
        case "$f" in .sparkle/*|"") continue ;; esac
        [ -f "$WT/$f" ] && lint+=("$WT/$f")
      done < "$TMPD/files"
      RENAMES=0
      if [ "${#lint[@]}" -gt 0 ]; then
        out=$(bash "$SCRIPT_DIR/glossary-lint.sh" "$TMPD/glossary" "${lint[@]}" 2>&1 < /dev/null); lrc=$?
        n=$(printf '%s\n' "$out" | tr -d '\r' | sed -n 's/^  RENAME (known non-canonical variant): *\([0-9][0-9]*\)$/\1/p' | head -n 1)
        if [ "$lrc" -gt 1 ] || [ -z "$n" ] || { [ "$lrc" -eq 0 ] && [ "$n" -ne 0 ]; } || { [ "$lrc" -eq 1 ] && [ "$n" -eq 0 ]; }; then
          add_fail "readable: scripts/glossary-lint.sh could not count this phase's RENAMEs (exit $lrc: $(printf '%s\n' "$out" | tr -d '\r' | grep . | tail -n 1 | cut -c1-160))"
          finish
        fi
        RENAMES="$n"
      fi
      NAMING_WHY="$mb has a glossary, so naming_glossary is a count (the lint finds $RENAMES RENAME(s) in this phase's files)"
    fi
  fi
fi

# The comparison. LC_ALL=C: the separators are matched byte for byte.
CHECK_AWK='
function fail(s) { print s }
function short(s) { return length(s) > 120 ? substr(s, 1, 117) "..." : s }
function isnum(v) { return v ~ /^(0|[1-9][0-9]*)$/ }
BEGIN { FS = "\t"; cl["readability-complexity"]; cl["code-smells"]; cl["process-integrity"]; cl["naming-glossary"] }
FILENAME == ARGV[1] { if ($1 != "") { mode[$1] = $2; ids[++nc] = $1; k = $1; gsub(/-/, "_", k); keyof[$1] = k; idof[k] = $1 }; next }
{ sub(/\r$/, ""); line = $0 }
line ~ /^#(#|##|###|####|#####) / {
  w = line; sub(/^#+ /, "", w); sub(/^[^A-Za-z]+/, "", w); sub(/[^A-Za-z].*$/, "", w); w = tolower(w)
  if (w != "blocker" && w != "major" && w != "minor") {
    if (!index(line, " · ")) next
    t2 = line; sub(/^[^·]*· /, "", t2); sub(/ ·.*$/, "", t2)
    if (w != "critical" && w != "high" && w != "medium" && w != "low" && t2 != "agent-rules" && t2 != "other" && !(t2 in mode)) next
  }
  if (line !~ /^### (Blocker|Major|Minor) · [a-z0-9-]+ · [^ ]+ — .+$/) {
    fail("heading: line " FNR " starts like a finding but is not `### <Blocker|Major|Minor> · <tag> · <location> — <title>`: " short(line)); next
  }
  rest = substr(line, 5); sep = " · "
  i = index(rest, sep); sev = substr(rest, 1, i - 1); rest = substr(rest, i + length(sep))
  i = index(rest, sep); tag = substr(rest, 1, i - 1)
  if (tag != "agent-rules" && tag != "other" && !(tag in mode))
    fail("tag: line " FNR " files a " sev " under " tag ", a lens the dispatch did not carry (tag a carried lens, agent-rules or other)")
  F[tag]++; if (sev == "Blocker") B[tag]++
  next
}
line ~ /^[[:space:]]*([-*][[:space:]]*)?(\*\*)?Lens results:/ { nlr++; lr = line; lrat = lrat (lrat == "" ? "" : ", ") FNR }
END {
  if (nlr != 1) {
    if (nlr == 0) fail("parse: the report has no `Lens results:` line")
    else fail("parse: the report has " nlr " `Lens results:` lines (lines " lrat "); it carries one")
  } else {
    body = lr; sub(/^.*Lens results:(\*\*)?[[:space:]]*/, "", body)
    if (body !~ /^\{.*\}[[:space:]]*$/) { fail("parse: the `Lens results:` line is not {key: value, ...}: " short(body)); parsed = 0 }
    else {
      parsed = 1; sub(/^\{/, "", body); sub(/\}[[:space:]]*$/, "", body)
      n = (body ~ /^[[:space:]]*$/) ? 0 : split(body, ent, ",")
      for (j = 1; j <= n; j++) {
        e = ent[j]; gsub(/^[[:space:]]+|[[:space:]]+$/, "", e)
        if (e !~ /^[a-z][a-z0-9_]*:[[:space:]]*[^[:space:]]/) { fail("parse: `Lens results:` entry `" short(e) "` is not key: value"); continue }
        k = e; sub(/:.*$/, "", k); v = e; sub(/^[^:]*:[[:space:]]*/, "", v)
        if (k in val) { fail("parse: `Lens results:` gives " k " twice"); bad[k] = 1; continue }
        val[k] = v
        if (v !~ /^(pass|blocking-[1-9][0-9]*|0|[1-9][0-9]*|n\/a)$/) { fail("parse: " k " is `" short(v) "`, not pass, blocking-<N>, a count or n/a"); bad[k] = 1 }
        if (!(k in idof)) fail("keys: `Lens results:` gives " k ", which names no lens the dispatch carried")
      }
    }
    for (c = 1; parsed && c <= nc; c++) {
      id = ids[c]; k = keyof[id]
      if (!(k in val)) { fail("keys: lens " id " was carried, and `Lens results:` gives no " k); continue }
      if (!(k in bad)) judge(id, k, val[k])
    }
  }
  if (renames >= 0 && ("naming-glossary" in mode) && F["naming-glossary"] + 0 < renames + 0)
    fail("naming: scripts/glossary-lint.sh finds " renames " RENAME(s) in this phase'"'"'s files, and " F["naming-glossary"] + 0 " finding(s) carry the naming-glossary tag: run the naming lens'"'"'s glossary check and file each one")
}
function judge(id, k, v,   m, b, f, nn) {
  m = mode[id]; b = B[id] + 0; f = F[id] + 0
  if (m != "enforce" && m != "advise") {
    fail("readable: lens " id " was carried, but scripts/quality-lenses.sh gives it mode `" m "`, so its value cannot be judged (did quality.md change since the dispatch? dispatch the standards agent again)"); return
  }
  if (v == "n/a" && (id == "observability" || id == "naming-glossary")) {
    if (f > 0) fail("count: " k " is n/a, but " f " finding(s) carry the " id " tag")
    if (id == "naming-glossary" && naming_why != "") fail("naming: naming_glossary is n/a, but " naming_why)
    return
  }
  if (m == "advise" && b > 0) fail("advise: lens " id " is advise, and " b " Blocker(s) carry its tag: an advise lens never blocks")
  if (id in cl) {
    if (!isnum(v)) fail("count: " k " is `" v "`; " id " gives the number of findings carrying its tag in either mode, here " f)
    else if (v + 0 != f) fail("count: " k " is " v ", and " f " finding(s) carry the " id " tag")
    return
  }
  if (m == "advise") {
    if (!isnum(v)) fail("advise: " k " is `" v "`; an advise lens gives the number of findings carrying its tag, here " f)
    else if (v + 0 != f) fail("advise: " k " is " v ", and " f " finding(s) carry the " id " tag")
    return
  }
  if (v == "pass") { if (b > 0) fail("enforce: " k " is pass, and " b " Blocker(s) carry the " id " tag") }
  else if (v ~ /^blocking-/) { nn = substr(v, 10) + 0; if (nn != b) fail("enforce: " k " is " v ", and " b " Blocker(s) carry the " id " tag") }
  else fail("enforce: " k " is `" v "`; an enforce lens gives pass or blocking-<N>, here " (b ? "blocking-" b : "pass"))
}
'
while IFS= read -r line; do
  [ -n "$line" ] && add_fail "$line"
done < <(LC_ALL=C awk -v renames="$RENAMES" -v naming_why="$NAMING_WHY" "$CHECK_AWK" "$TMPD/lenses" "$REPORT")
finish
