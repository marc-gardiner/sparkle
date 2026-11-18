#!/usr/bin/env bash
# Deterministic check of a bug hunt's record (`/sparkle:bug-hunt`; docs/whole-repo-sweeps-design.md
# § Bug hunt, § What the script proves).
#
# What it is for: a hunter that is rewarded for bugs will report bugs. A hunt is only worth its
# name when each bug it calls verified failed a test that ran, when what the hunt did not look at is
# worked out and not typed, and when the hunt changed no production code. This script checks the
# hunt's record (the remediation document, whose format is the hunt record of
# context/bug-hunt/remediation-template.md) against git and against the test-run record that
# hooks/test-run-record.sh keeps. Tier 2 on the determinism ladder: the model writes the record, the
# script verifies what can be verified. The session runs it at the hunt's check step, never the hunter
# whose record it reads: a gate the checked party runs on itself is not a gate
# (scripts/commit-guard.sh).
#
# Usage: bug-hunt-guard.sh [--root <repo>] --base <ref> <record>
#   --root    the repository whose checked-out branch is the hunt branch, `sparkle/bug-hunt-<date>`
#             (default: the git top level of the current directory)
#   --base    the ref the hunt was cut from (`origin/<pr_target>`). Required, so the last check cannot
#             be skipped by leaving it out
#   <record>  the hunt document
# There is deliberately NO override/skip flag, and no "no record is fine" path: an unknown flag, a
# missing or empty record, a branch that is not `sparkle/bug-hunt-<date>`, or a --base that does not
# resolve is exit 2, never PASS. The hunt's slug is the branch minus `sparkle/`; the test-run record
# is `<git common dir>/sparkle-test-runs.log`.
#
# The record, read as lines that start with a key anywhere in the file (a value may continue on the
# following lines that start with two spaces, and a finding block ends at a blank line; everything
# else is ignored):
#
#   HUNT: <date>               GATE: <PROJECT>_BUGHUNT       CEILING: <n> | none      SCOPE: <text>
#   PROOF COMMIT: <full 40-character sha>
#   AREAS CHARTERED: <area>; <area>; ...       AREAS SWEPT: <area>; ...
#   NOT SWEPT: <area> — <why>                  (once per area)
#   KNOWN NOT BUG: <what> — <why>              (once per item)
#   COUNTS: verified=<v> code-read=<r> blocker=<a> major=<b> minor=<c> decisions=<d>
#
#   FINDING: BUG-<n>
#   Title: / Severity: Blocker | Major | Minor / Status: verified | code-read / Area: / Where: <file> — <symbol>
#   Failure: / Repro: <test file> — <test name> / Gate on: fail (<the runner's line>) / Gate off: pass
#   Suggested test: / Fix: / Ratchet: / Decision: <the question> | Measured: <the number and what it counts>
#
# Checks (one `ok` or `FAIL` line each; a check with several offences prints one FAIL line per offence):
#   verified-proof     every `Status: verified` block names a Repro (<file> — <name>) whose file is changed between
#                      --base and PROOF COMMIT and holds <name> and the GATE word, has `Gate on: fail (<non-empty>)`
#                      and `Gate off: pass`; and the test-run record holds, for the hunt's slug and the code hash of
#                      PROOF COMMIT, a failing run whose command carries the word `<GATE>=1`, then a later passing
#                      run whose command does not. GATE matches ^[A-Z][A-Z0-9_]*_BUGHUNT$
#   code-read-apart    every block's Status is verified or code-read, and a code-read block carries no Repro, Gate on
#                      or Gate off line: a reading is never shown as proof
#   not-swept          the NOT SWEPT areas, each with a reason, are the chartered areas minus the swept ones; swept is
#                      a subset of chartered; every finding's Area is swept
#   counts             every block has Severity, Status, Area, Where, Failure and Fix, and a Severity of Blocker,
#                      Major or Minor (INFO is out of a hunt); the BUG ids are unique; COUNTS equals the tally
#   decision-measured  every `Decision:` line carries `| Measured:` and text with a digit in it
#   tests-only         <base>..<PROOF COMMIT> changes only test files (scripts/lib/source-files.sh is_test),
#                      <PROOF COMMIT>..HEAD changes only the record file, and PROOF COMMIT is an ancestor of HEAD:
#                      "the hunt never edits production code" as a check
#
# What it cannot prove, and the hand-off says so: that the right files were read, that a severity is
# right, that a repro asserts the invariant and not one fix, that the failing run with the gate on failed
# for the stated reason (the log holds an exit code, not which test failed), or that the run with the gate
# off was the whole suite. A runner the hook does not recognise records nothing, so its findings stay
# code-read. A finding it calls verified is one the record backs, not one it has re-run.
#
# Exit 0 = PASS, 1 = FAIL (every offence is printed), 2 = usage/error.
# Bash 3.2 safe: no associative arrays, no mapfile.

# The block loops read all fourteen cells of a finding, so each name stays in step with the awk's
# output order; a loop uses only the ones its check needs.
# shellcheck disable=SC2034
set -uo pipefail
export LC_ALL=C

die() { printf 'bug-hunt-guard: %s\n' "$1" >&2; exit 2; }

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/code-hash.sh
. "$HERE/lib/code-hash.sh"
# shellcheck source=lib/source-files.sh
. "$HERE/lib/source-files.sh"

USAGE="usage: bug-hunt-guard.sh [--root <repo>] --base <ref> <record>"
ROOT="" BASE="" RECORD="" HAVE_RECORD=0
while [ $# -gt 0 ]; do
  case "$1" in
    --root) [ $# -ge 2 ] && [ -n "$2" ] || die "--root takes a repository"; ROOT="$2"; shift 2 ;;
    --base) [ $# -ge 2 ] && [ -n "$2" ] || die "--base takes a ref"; BASE="$2"; shift 2 ;;
    -*) die "unknown flag '$1' — this gate has no override flags; the flags are --root and --base" ;;
    *) [ "$HAVE_RECORD" -eq 0 ] || die "one record only — $USAGE"; RECORD="$1"; HAVE_RECORD=1; shift ;;
  esac
done
[ "$HAVE_RECORD" -eq 1 ] && [ -n "$RECORD" ] || die "$USAGE"
[ -n "$BASE" ] || die "--base is required: the ref the hunt was cut from, so the tests-only check can read the branch's changes — $USAGE"
[ -f "$RECORD" ] || die "record not found: $RECORD"

if [ -n "$ROOT" ]; then
  [ -d "$ROOT" ] || die "not a directory: $ROOT"
else
  ROOT="."
fi
ROOT=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || die "not a git repository: ${ROOT}"

BRANCH=$(git -C "$ROOT" branch --show-current 2>/dev/null)
HUNT_RE='^sparkle/bug-hunt-[0-9]{4}-[0-9]{2}-[0-9]{2}(-[0-9]+)?$'
[[ "$BRANCH" =~ $HUNT_RE ]] || die "the checked-out branch is '${BRANCH:-<detached>}', not sparkle/bug-hunt-<date>: the hunt is judged on its own branch"
SLUG="${BRANCH#sparkle/}"

BASE_ID=$(git -C "$ROOT" rev-parse --verify --quiet "$BASE^{commit}" 2>/dev/null) || die "--base '$BASE' does not resolve to a commit in $ROOT"

# Read once; strip CR so a record written on Windows does not fail every match.
TEXT=$(<"$RECORD")
TEXT=${TEXT//$'\r'/}
[ -n "${TEXT//[[:space:]]/}" ] || die "record is empty — 'the hunt wrote no record' and 'the hunt found nothing and proved it' must not look alike"

# The record's path from the repo root, as git writes it (for tests-only). It stays empty when the
# record lies outside the repository, and then nothing after PROOF COMMIT may change.
REC_REL=""
rec_dir=$(dirname "$RECORD")
rec_top=$(git -C "$rec_dir" rev-parse --show-toplevel 2>/dev/null) || rec_top=""
if [ -n "$rec_top" ] && [ "$rec_top" = "$ROOT" ]; then
  rec_prefix=$(git -C "$rec_dir" rev-parse --show-prefix 2>/dev/null) || rec_prefix=""
  REC_REL="${rec_prefix}$(basename "$RECORD")"
fi

fails=0
FAILED=" "
fail() { printf 'FAIL  %s: %s\n' "$1" "$2"; fails=$((fails + 1)); FAILED="$FAILED$1 "; }
passed() { case "$FAILED" in *" $1 "*) ;; *) printf 'ok    %s: %s\n' "$1" "$2" ;; esac; }

# --- read the record ----------------------------------------------------------------------------
# One awk pass. Output, tab separated, every value trimmed and prefixed `+` (present) so that no cell
# is empty, and a key that is missing from a block is `-`:
#   H <key> +<value>                             one per header line, in file order
#   B +<id> +<Severity> +<Status> +<Area> +<Where> +<Failure> +<Repro> +<Gate on> +<Gate off>
#     +<Suggested test> +<Fix> +<Decision> +<Ratchet> +<Title>     one per finding, first occurrence of a key wins
# Severity, Status and Gate off come out in lower case. The shell then forks nothing per finding:
# the pass over a hunt's record is what the Windows runs of this script wait on.
PARSED=$(printf '%s\n' "$TEXT" | awk '
  function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
  function flat(s) { gsub(/\t/, " ", s); return s }
  function flush(   i, line, v) {
    if (!inblk) return
    line = "B\t+" bid
    for (i = 1; i <= nf; i++) {
      if (fk[i] in bf) {
        v = trim(bf[fk[i]])
        if (fk[i] == "Severity" || fk[i] == "Status" || fk[i] == "Gate off") v = tolower(v)
        line = line "\t+" v
      } else line = line "\t-"
    }
    print line
    split("", bf); inblk = 0
  }
  BEGIN {
    n = split("HUNT|GATE|CEILING|SCOPE|PROOF COMMIT|AREAS CHARTERED|AREAS SWEPT|NOT SWEPT|KNOWN NOT BUG|COUNTS", hl, "|")
    for (i = 1; i <= n; i++) hk[hl[i]] = 1
    nf = split("Severity|Status|Area|Where|Failure|Repro|Gate on|Gate off|Suggested test|Fix|Decision|Ratchet|Title", fk, "|")
    for (i = 1; i <= nf; i++) bk[fk[i]] = 1
    inblk = 0; lastkind = ""; hn = 0
  }
  {
    sub(/\r$/, "")
    if ($0 ~ /^[ \t]*$/) { flush(); lastkind = ""; next }
    if ($0 ~ /^  / && lastkind != "") {
      if (lastkind == "H") hv[hn] = hv[hn] " " trim($0)
      else bf[lastkey] = bf[lastkey] " " trim($0)
      next
    }
    if (match($0, /^[A-Za-z][A-Za-z ]*:/)) {
      key = trim(substr($0, 1, RLENGTH - 1)); rest = trim(substr($0, RLENGTH + 1))
      if (key == "FINDING") {
        flush(); inblk = 1; bid = flat(rest); lastkind = ""; next
      }
      if (key in hk) {
        hn++; hkey[hn] = key; hv[hn] = rest; lastkind = "H"; next
      }
      if (inblk && (key in bk)) {
        if (!(key in bf)) bf[key] = flat(rest)
        lastkind = "B"; lastkey = key; next
      }
    }
    lastkind = ""
  }
  END {
    flush()
    for (i = 1; i <= hn; i++) printf "H\t%s\t+%s\n", hkey[i], flat(trim(hv[i]))
  }
')

# Split the awk output once into variables. A single-valued header takes its first line.
BLOCKS=""
GATE="" PROOF="" CHARTERED="" SWEPT="" COUNTS="" NOT_SWEPT=""
HAS_PROOF=0 HAS_CHARTERED=0 HAS_SWEPT=0 HAS_COUNTS=0 HAS_GATE=0
TAB=$'\t'
while IFS= read -r line; do
  case "$line" in
    "B$TAB"*) BLOCKS="$BLOCKS$line"$'\n' ;;
    "H${TAB}GATE$TAB"*) [ "$HAS_GATE" -eq 1 ] || { HAS_GATE=1; GATE=${line#"H${TAB}GATE$TAB+"}; } ;;
    "H${TAB}PROOF COMMIT$TAB"*) [ "$HAS_PROOF" -eq 1 ] || { HAS_PROOF=1; PROOF=${line#"H${TAB}PROOF COMMIT$TAB+"}; } ;;
    "H${TAB}AREAS CHARTERED$TAB"*) [ "$HAS_CHARTERED" -eq 1 ] || { HAS_CHARTERED=1; CHARTERED=${line#"H${TAB}AREAS CHARTERED$TAB+"}; } ;;
    "H${TAB}AREAS SWEPT$TAB"*) [ "$HAS_SWEPT" -eq 1 ] || { HAS_SWEPT=1; SWEPT=${line#"H${TAB}AREAS SWEPT$TAB+"}; } ;;
    "H${TAB}COUNTS$TAB"*) [ "$HAS_COUNTS" -eq 1 ] || { HAS_COUNTS=1; COUNTS=${line#"H${TAB}COUNTS$TAB+"}; } ;;
    "H${TAB}NOT SWEPT$TAB"*) NOT_SWEPT="$NOT_SWEPT${line#"H${TAB}NOT SWEPT$TAB+"}"$'\n' ;;
  esac
done <<EOF
$PARSED
EOF

# Small helpers; none forks.
# has <cell> -- 0 when the key was in the block. A cell is `+<value>` or `-`: the value is ${cell:1}.
has() { [ "${1:0:1}" = + ]; }
# blank <value> -- 0 when the value is empty or only whitespace.
blank() { [ -z "${1//[[:space:]]/}" ]; }
# trim <value> -- TRIMMED is the value without leading and trailing whitespace.
trim() { TRIMMED="$1"; TRIMMED="${TRIMMED#"${TRIMMED%%[![:space:]]*}"}"; TRIMMED="${TRIMMED%"${TRIMMED##*[![:space:]]}"}"; }
# in_set <item> <newline list> -- 0 when the item is a line of the list.
in_set() { case $'\n'"$2"$'\n' in *$'\n'"$1"$'\n'*) return 0 ;; esac; return 1; }
# set_list <text split on ;> -- SET is its trimmed, non-empty items, one per line (repeats stay: the
# checks compare with set_minus both ways, so order and repeats do not matter).
set_list() {
  local IFS=';' item out=""
  set -f
  for item in $1; do
    trim "$item"
    [ -z "$TRIMMED" ] || out="$out$TRIMMED"$'\n'
  done
  set +f
  SET="$out"
}
# set_minus <list a> <list b> -- SET is a's lines that are not lines of b.
set_minus() {
  local line out=""
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    in_set "$line" "$2" || out="$out$line"$'\n'
  done <<EOF
$1
EOF
  SET="$out"
}
one_line() { local s="${1%$'\n'}"; printf '%s' "${s//$'\n'/, }"; }

GATE_RE='^[A-Z][A-Z0-9_]*_BUGHUNT$'
SHA_RE='^[0-9a-f]{40}$'

# PROOF COMMIT, resolved once for the checks that need it; PROOF_WHY says how far it got.
PROOF_WHY=""
PROOF_ID=""
if [ "$HAS_PROOF" -eq 0 ] || blank "$PROOF"; then
  PROOF_WHY="the record has no 'PROOF COMMIT:' line"
elif ! [[ "$PROOF" =~ $SHA_RE ]]; then
  PROOF_WHY="PROOF COMMIT '$PROOF' is not a full 40-character sha"
elif PROOF_ID=$(git -C "$ROOT" rev-parse --verify --quiet "$PROOF^{commit}" 2>/dev/null); then
  :
else
  PROOF_ID=""
  PROOF_WHY="PROOF COMMIT $PROOF is not a commit in this repository"
fi

# The files the hunt's own commits changed, base to proof commit (the merge base, so a base that moved
# on is not read as the hunt undoing it), renames split into a delete and an add.
CHANGED=""
CHANGED_OK=0
if [ -n "$PROOF_ID" ]; then
  if CHANGED=$(git -C "$ROOT" -c core.quotepath=off diff --name-only --no-renames "$BASE_ID...$PROOF_ID" 2>/dev/null); then
    CHANGED_OK=1
  fi
fi

# --- verified-proof ---------------------------------------------------------------------------------
check_verified_proof() {
  local c=verified-proof _k id sev st area where failure repro gon goff sugg fix dec rat title
  local n=0 name file content log common hash result gon_re
  gon_re='^[Ff][Aa][Ii][Ll][[:space:]]*\(.*[^[:space:]()].*\)[[:space:]]*$'
  while IFS=$'\t' read -r _k id sev st area where failure repro gon goff sugg fix dec rat title; do
    [ "$_k" = B ] || continue
    [ "${st:1}" = verified ] || continue
    n=$((n + 1))
    id=${id:1}; [ -n "$id" ] || id="<unnamed FINDING>"
    # Repro: <file> — <name>
    repro=${repro:1}
    if [ -z "$repro" ] || [[ "$repro" != *" — "* ]]; then
      fail verified-proof "$id: verified, but 'Repro:' is '${repro:-<missing>}' (must be: <test file> — <test name>)"
    else
      trim "${repro%% — *}"; file=$TRIMMED
      trim "${repro#* — }"; name=$TRIMMED
      if [ -z "$file" ] || [ -z "$name" ]; then
        fail verified-proof "$id: 'Repro:' names no test file or no test name ('$repro')"
      elif [ "$CHANGED_OK" -ne 1 ]; then
        fail verified-proof "$id: cannot read the hunt's changes (${PROOF_WHY:-git diff failed between $BASE and PROOF COMMIT}), so the repro file '$file' cannot be shown"
      elif ! in_set "$file" "$CHANGED"; then
        fail verified-proof "$id: the repro file '$file' is not changed between $BASE and PROOF COMMIT"
      else
        content=$(MSYS_NO_PATHCONV=1 git -C "$ROOT" show "$PROOF_ID:$file" 2>/dev/null) || content=""
        if [ -z "$content" ]; then
          fail verified-proof "$id: the repro file '$file' cannot be read at PROOF COMMIT"
        else
          case "$content" in
            *"$name"*) ;;
            *) fail verified-proof "$id: the repro file '$file' does not contain the test name '$name'" ;;
          esac
          if [ -n "$GATE" ]; then
            case "$content" in
              *"$GATE"*) ;;
              *) fail verified-proof "$id: the repro file '$file' does not mention the gate $GATE: the test is not gated off by default" ;;
            esac
          fi
        fi
      fi
    fi
    # Gate on: fail (<something>)
    gon=${gon:1}
    [[ "$gon" =~ $gon_re ]] \
      || fail verified-proof "$id: verified, but 'Gate on:' is '${gon:-<missing>}' (must be: fail (<the runner's failure line>))"
    goff=${goff:1}
    [ "$goff" = pass ] \
      || fail verified-proof "$id: verified, but 'Gate off:' is '${goff:-<missing>}' (must be: pass)"
  done <<EOF
$BLOCKS
EOF
  if [ "$n" -eq 0 ]; then
    passed "$c" "no finding is marked verified, so there is no run to prove"
    return 0
  fi
  # The gate and the runs.
  [[ "$GATE" =~ $GATE_RE ]] \
    || fail verified-proof "GATE is '${GATE:-<missing>}', not <PROJECT>_BUGHUNT (^[A-Z][A-Z0-9_]*_BUGHUNT\$)"
  if [ -n "$PROOF_WHY" ]; then
    fail verified-proof "$PROOF_WHY, so the runs on it cannot be found"
  else
    common=$(git -C "$ROOT" rev-parse --git-common-dir 2>/dev/null) || common=""
    case "$common" in /*|[A-Za-z]:*) ;; *) common="$ROOT/$common" ;; esac
    log="$common/sparkle-test-runs.log"
    if [ -z "$common" ] || [ ! -f "$log" ]; then
      fail verified-proof "no test-run log at ${log}, so no failing-then-passing run can be shown for $SLUG (are the plugin hooks running? they need jq)"
    elif ! [[ "$GATE" =~ $GATE_RE ]]; then
      : # already reported above
    else
      hash=$(code_hash_tree "$ROOT" "$PROOF_ID") || hash=""
      if [ -z "$hash" ]; then
        fail verified-proof "cannot read the code of PROOF COMMIT to compare with the recorded runs"
      else
        result=$(awk -F'\t' -v s="$SLUG" -v h="$hash" -v g="$GATE" '
          { sub(/\r$/, "", $6) }
          $3 == s && $5 == h && ($4 == "pass" || $4 == "fail") {
            on = 0; k = split($6, w, /[ ]+/)
            for (i = 1; i <= k; i++) if (w[i] == g "=1") on = 1
            if ($4 == "fail" && on) seenfail = 1
            else if ($4 == "pass" && !on && seenfail) ok = 1
            runs++
          }
          END { print (ok ? "ok" : (seenfail ? "nopass" : (runs > 0 ? "nofail" : "norun"))) }' "$log")
        case "$result" in
          ok) ;;
          nopass) fail verified-proof "the run record holds a failing run with $GATE=1 on the proof commit, but no passing run without it after it" ;;
          nofail) fail verified-proof "the run record holds runs on the proof commit for $SLUG, but none failing with the word $GATE=1 in its command" ;;
          *) fail verified-proof "no test run is recorded for $SLUG on the code of PROOF COMMIT (code hash ${hash:0:12}): run the gated tests on that commit with the project's test command on its own (no pipe, ';' or '||' after it), so hooks/test-run-record.sh can record each exit code" ;;
        esac
      fi
    fi
  fi
  passed "$c" "$n verified finding(s), each with a gated repro and a recorded failing run with the gate on, then a passing run with it off"
}

# --- code-read-apart --------------------------------------------------------------------------------
check_code_read_apart() {
  local c=code-read-apart _k id sev st area where failure repro gon goff sugg fix dec rat title k=0
  while IFS=$'\t' read -r _k id sev st area where failure repro gon goff sugg fix dec rat title; do
    [ "$_k" = B ] || continue
    k=$((k + 1))
    id=${id:1}; [ -n "$id" ] || id="<unnamed FINDING>"
    case "${st:1}" in
      verified) ;;
      code-read)
        has "$repro" && fail code-read-apart "$id: code-read, but it carries a 'Repro:' line (a reading is not shown as proof)"
        has "$gon" && fail code-read-apart "$id: code-read, but it carries a 'Gate on:' line"
        has "$goff" && fail code-read-apart "$id: code-read, but it carries a 'Gate off:' line"
        ;;
      *) fail code-read-apart "$id: Status is '${st:1}', not verified or code-read" ;;
    esac
  done <<EOF
$BLOCKS
EOF
  passed "$c" "$k finding(s), every status verified or code-read, no code-read finding shown as proof"
}

# --- not-swept --------------------------------------------------------------------------------------
check_not_swept() {
  local c=not-swept chartered swept expect actual v area why extra missing bad
  local _k id sev st barea
  if [ "$HAS_CHARTERED" -eq 0 ]; then
    fail not-swept "the record has no 'AREAS CHARTERED:' line, so what was not looked at cannot be worked out"
    return 0
  fi
  if [ "$HAS_SWEPT" -eq 0 ]; then
    fail not-swept "the record has no 'AREAS SWEPT:' line"
    return 0
  fi
  set_list "$CHARTERED"; chartered=$SET
  set_list "$SWEPT"; swept=$SET
  [ -n "$chartered" ] || fail not-swept "'AREAS CHARTERED:' lists no area: a hunt charters at least the folder it was pointed at"
  set_minus "$chartered" "$swept"; expect=$SET
  # The NOT SWEPT lines: <area> — <why>.
  actual=""
  while IFS= read -r v; do
    [ -n "$v" ] || continue
    if [[ "$v" == *" — "* ]]; then
      trim "${v%% — *}"; area=$TRIMMED
      trim "${v#* — }"; why=$TRIMMED
    else
      trim "$v"; area=$TRIMMED; why=""
    fi
    if [ -z "$area" ]; then fail not-swept "a 'NOT SWEPT:' line names no area ('$v')"; continue; fi
    if [ -z "$why" ]; then fail not-swept "NOT SWEPT '$area' has no reason (write: <area> — <why>)"; fi
    actual="$actual$area"$'\n'
  done <<EOF
$NOT_SWEPT
EOF
  set_minus "$expect" "$actual"; missing=$SET
  set_minus "$actual" "$expect"; extra=$SET
  [ -z "$missing" ] || fail not-swept "chartered but not swept, and not listed under NOT SWEPT: $(one_line "$missing")"
  [ -z "$extra" ] || fail not-swept "listed under NOT SWEPT, but chartered-minus-swept does not hold them: $(one_line "$extra")"
  set_minus "$swept" "$chartered"; bad=$SET
  [ -z "$bad" ] || fail not-swept "swept but never chartered: $(one_line "$bad")"
  # Every finding's area is a swept one.
  while IFS=$'\t' read -r _k id sev st barea _; do
    [ "$_k" = B ] || continue
    id=${id:1}; [ -n "$id" ] || id="<unnamed FINDING>"
    area=${barea:1}
    [ -n "$area" ] || continue   # a missing Area is the counts check's
    in_set "$area" "$swept" || fail not-swept "$id: its Area '$area' is not among the swept areas"
  done <<EOF
$BLOCKS
EOF
  passed "$c" "NOT SWEPT is the chartered areas minus the swept ones ($(one_line "$expect" | wc -w | tr -d ' ') not swept)"
}

# --- counts -----------------------------------------------------------------------------------------
check_counts() {
  local c=counts _k id sev st area where failure repro gon goff sugg fix dec rat title
  local k=0 v=0 r=0 a=0 b=0 mi=0 d=0 ids="|" miss counts_re id_re="^BUG-[0-9]+$"
  while IFS=$'\t' read -r _k id sev st area where failure repro gon goff sugg fix dec rat title; do
    [ "$_k" = B ] || continue
    k=$((k + 1))
    id=${id:1}
    if [[ "$id" =~ $id_re ]]; then
      case "$ids" in *"|$id|"*) fail counts "$id: the id is used by two findings" ;; esac
      ids="$ids$id|"
    else
      fail counts "FINDING '${id:-<empty>}' is not BUG-<n>"
      id="${id:-<unnamed FINDING>}"
    fi
    miss=""
    { ! has "$sev" || blank "${sev:1}"; } && miss="$miss Severity"
    { ! has "$st" || blank "${st:1}"; } && miss="$miss Status"
    { ! has "$area" || blank "${area:1}"; } && miss="$miss Area"
    { ! has "$where" || blank "${where:1}"; } && miss="$miss Where"
    { ! has "$failure" || blank "${failure:1}"; } && miss="$miss Failure"
    { ! has "$fix" || blank "${fix:1}"; } && miss="$miss Fix"
    [ -z "$miss" ] || fail counts "$id: missing or empty:$miss"
    case "${sev:1}" in
      blocker) a=$((a + 1)) ;;
      major) b=$((b + 1)) ;;
      minor) mi=$((mi + 1)) ;;
      info) fail counts "$id: Severity is INFO, which a hunt does not report or count: write it as a KNOWN NOT BUG line" ;;
      "") ;;   # already named as missing
      *) fail counts "$id: Severity is '${sev:1}', not Blocker, Major or Minor" ;;
    esac
    case "${st:1}" in verified) v=$((v + 1)) ;; code-read) r=$((r + 1)) ;; esac
    has "$dec" && d=$((d + 1))
  done <<EOF
$BLOCKS
EOF
  if [ "$HAS_COUNTS" -eq 0 ]; then
    fail counts "the record has no 'COUNTS:' line"
  else
    counts_re='^verified=([0-9]+) code-read=([0-9]+) blocker=([0-9]+) major=([0-9]+) minor=([0-9]+) decisions=([0-9]+)$'
    if [[ "$COUNTS" =~ $counts_re ]]; then
      # BASH_REMATCH is read at once: the next [[ =~ ]] would replace it.
      local rv=${BASH_REMATCH[1]} rr=${BASH_REMATCH[2]} ra=${BASH_REMATCH[3]} rb=${BASH_REMATCH[4]} rm=${BASH_REMATCH[5]} rd=${BASH_REMATCH[6]}
      [ "$((10#$rv))" -eq "$v" ] || fail counts "COUNTS says verified=$rv; the findings hold $v verified"
      [ "$((10#$rr))" -eq "$r" ] || fail counts "COUNTS says code-read=$rr; the findings hold $r code-read"
      [ "$((10#$ra))" -eq "$a" ] || fail counts "COUNTS says blocker=$ra; the findings hold $a Blocker"
      [ "$((10#$rb))" -eq "$b" ] || fail counts "COUNTS says major=$rb; the findings hold $b Major"
      [ "$((10#$rm))" -eq "$mi" ] || fail counts "COUNTS says minor=$rm; the findings hold $mi Minor"
      [ "$((10#$rd))" -eq "$d" ] || fail counts "COUNTS says decisions=$rd; the findings hold $d with a Decision line"
    else
      fail counts "COUNTS is '$COUNTS', not: verified=<v> code-read=<r> blocker=<a> major=<b> minor=<c> decisions=<d>"
    fi
  fi
  passed "$c" "$k finding(s); COUNTS equals the tally (verified $v, code-read $r, blocker $a, major $b, minor $mi, decisions $d)"
}

# --- decision-measured ------------------------------------------------------------------------------
check_decision_measured() {
  local c=decision-measured _k id sev st area where failure repro gon goff sugg fix dec rat title m n=0 dec_re
  # The text after the LAST '| Measured:' (the question may hold a '|'): the first group takes the longest match.
  dec_re='^(.*)\|[[:space:]]*Measured:[[:space:]]*(.*)$'
  while IFS=$'\t' read -r _k id sev st area where failure repro gon goff sugg fix dec rat title; do
    [ "$_k" = B ] || continue
    has "$dec" || continue
    n=$((n + 1))
    id=${id:1}; [ -n "$id" ] || id="<unnamed FINDING>"
    dec=${dec:1}
    m=""
    if [[ "$dec" =~ $dec_re ]]; then m=${BASH_REMATCH[2]}; fi
    if [ -z "$m" ]; then
      fail decision-measured "$id: the Decision line has no '| Measured: <the number and what it counts>' (a ruling with no measurement gets the cautious answer by default)"
    elif [[ "$m" != *[0-9]* ]]; then
      fail decision-measured "$id: 'Measured:' holds no number ('$m')"
    fi
  done <<EOF
$BLOCKS
EOF
  passed "$c" "$n decision item(s), each with a measured number"
}

# --- tests-only -------------------------------------------------------------------------------------
check_tests_only() {
  local c=tests-only f bad="" later
  if [ -n "$PROOF_WHY" ]; then
    fail tests-only "$PROOF_WHY, so the hunt's changes cannot be listed"
    return 0
  fi
  if [ "$CHANGED_OK" -ne 1 ]; then
    fail tests-only "git could not list the changes between $BASE and PROOF COMMIT"
    return 0
  fi
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    is_test "$f" || bad="$bad $f"
  done <<EOF
$CHANGED
EOF
  [ -z "$bad" ] || fail tests-only "the hunt changed files that are not tests (it never edits production code):${bad:0:300}"
  if ! git -C "$ROOT" merge-base --is-ancestor "$PROOF_ID" HEAD 2>/dev/null; then
    fail tests-only "PROOF COMMIT is not an ancestor of HEAD: the runs were not made on this branch's history"
    return 0
  fi
  later=$(git -C "$ROOT" -c core.quotepath=off diff --name-only --no-renames "$PROOF_ID" HEAD 2>/dev/null) || {
    fail tests-only "git could not list the changes between PROOF COMMIT and HEAD"; return 0; }
  bad=""
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    [ -n "$REC_REL" ] && [ "$f" = "$REC_REL" ] || bad="$bad $f"
  done <<EOF
$later
EOF
  [ -z "$bad" ] || fail tests-only "after PROOF COMMIT the branch changed more than the record${REC_REL:+ ($REC_REL)}:${bad:0:300}"
  passed "$c" "only test files changed up to PROOF COMMIT, and only the record after it"
}

check_verified_proof
check_code_read_apart
check_not_swept
check_counts
check_decision_measured
check_tests_only

printf '\n'
if [ "$fails" -gt 0 ]; then
  printf 'VERDICT: FAIL (%d blocking)\n' "$fails"
  exit 1
fi
printf 'VERDICT: PASS (0 blocking)\n'
exit 0
