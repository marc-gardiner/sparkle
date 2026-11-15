#!/usr/bin/env bash
# The one check of .sparkle/profile.md (ROADMAP.md Phase 69). It replaces placeholder-scan.sh.
#
# The profile is one file with fixed sections, each answering a question a reader asks
# (templates/profile-template.md is the format). A section exists only when it holds an answer.
# `## Sources` has one row per question saying where the answer stands:
#   value    read from the code; may be hand-edited
#   derived  a digest of named project docs; regenerated, never hand-edited; carries the docs'
#            paths and each one's git blob id, so a moved doc is noticed
#   owner    given by the human; no project doc holds it
#   gap      not found and not answered; tracked in .sparkle/roadmap/profile-gaps.md
#   none     the human confirmed it does not exist (known-failures: the tests ran, none failed)
# Question ids and the section each one owns: purpose (Purpose), personas (Personas),
# principles (Principles), architecture (Architecture), layout (Layout), testing (Testing),
# stack (Stack), external-systems (External systems), commands (Commands), known-failures
# (Known Failures). commands and known-failures hold Sparkle-only values: value, gap or none.
#
# Usage (run from the repo root):
#   profile-check.sh [--file <path>] [--ref <ref>]
#       The check. <path> is .sparkle/profile.md by default. Without --ref the profile is the
#       working-tree file and its sources are read at HEAD. With --ref the profile is read from
#       that ref too (git show <ref>:<path>), so one snapshot is checked.
#         P1 shape        H1 `# Project profile`, the `<!-- sparkle:profile N ... -->` format
#                         comment, one `## Sources` section
#         P2 questions    every question id has exactly one Sources row, and no other id appears
#         P3 states       each state is value, derived, owner, gap or none
#         P4 sections     a section exists if and only if its state is value, derived or owner; no
#                         section outside the format; its first line is the marker for its state
#                         (`> Derived from <the Source paths> — ...`, `> Owner-given <the Checked
#                         date> — ...`, and no such marker on a value section); commands and
#                         known-failures are value, gap or none only
#         P5 sources      every Source path a Checked `blob <12 hex>` names exists at the ref (a
#                         derived row has one blob per path); a path whose blob moved prints
#                         `STALE <question> <path>`, which is a warning, never a failure
#         P6 gaps         every gap row's Source is .sparkle/roadmap/profile-gaps.md, which exists
#                         and has a bullet for that question
#         P7 commands     under ## Commands only ### Install, Test, Full Suite, Build, Lint, Type
#                         Check, Coverage, Evals, Latency, Run, once each; each has exactly one
#                         fenced block with a command line, or exactly one `None: <reason>` line;
#                         Evals and Latency one command line; Coverage with a block has a
#                         `Report:` line
#         P8 filler       no [bracketed placeholder], `To be determined`, `TBD`, `N/A` or
#                         **Assessed** anywhere; no <placeholder> in a ## Commands block but
#                         Test's (build fills in its file list)
#         P9 size         a derived or owner section has at most 15 body lines; the file at most
#                         250 lines (judgment: sized to keep the build agents' three sections near
#                         2 KB)
#         P10 secrets     no line matches a credential pattern hooks/secrets-scan-guard.sh
#                         blocks (hooks/lib/secret-patterns.sh)
#       Prints one `FAIL P<n> ...` line per problem, `STALE ...` lines, and a last PASS or FAIL
#       line. Exit 0 pass (stale lines allowed), 1 fail, 2 usage or no profile.
#   profile-check.sh --print <id>[,<id>...] [--file <path>] [--ref <ref>]
#       The sections of those questions, verbatim, headings included, in the order asked, after a
#       `STALE <question> <path>` line for each stale or missing source of them. A question with no
#       section prints nothing. Build's agents get principles, testing and layout this way. Exit 0.
#   profile-check.sh --provenance [<file>...]
#       Report only, exit 0 (default file .sparkle/profile.md). Per file: (a) how many lines are
#       still template text (a line identical to a templates/profile-template.md line that holds a
#       <placeholder>), (b) how many lines of the sections that are not derived repeat a run of 8
#       words that one of profile_docs' docs also has, so a copy with no pointer, and (c) the rest.
#       A section with more than 30% of its lines in (b) is a FINDING. The 8 words and the 30% are
#       judgment; tests/scripts/profile-check.test.sh pins them. Reads the docs from the working
#       tree.
#
# Both modes need a git checkout. There is deliberately NO override flag, per
# scripts/commit-guard.sh.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/profile.sh
. "$SCRIPT_DIR/lib/profile.sh"
# shellcheck source=../hooks/lib/secret-patterns.sh
. "$SCRIPT_DIR/../hooks/lib/secret-patterns.sh"

die() { printf 'profile-check: %s\n' "$1" >&2; exit 2; }

IDS=(purpose personas principles architecture layout testing stack external-systems commands known-failures)
STATES=(value derived owner gap none)
COMMAND_NAMES=(Install Test "Full Suite" Build Lint "Type Check" Coverage Evals Latency Run)
GAPS_FILE=".sparkle/roadmap/profile-gaps.md"
MAX_SECTION=15 MAX_FILE=250
PROV_WORDS=8 PROV_PCT=30
BT='`'
# <word ...>, the last character before the > not a space: `cmd <file>` is a placeholder,
# `cmd <in.txt >out.txt` is two redirections.
ANGLE_PLACEHOLDER_RE='<[A-Za-z][^<>]*[^<>[:space:]]>'

# heading_of <id> -- the section heading a question owns.
heading_of() {
  case "$1" in
    purpose) echo "Purpose" ;;          personas) echo "Personas" ;;
    principles) echo "Principles" ;;    architecture) echo "Architecture" ;;
    layout) echo "Layout" ;;            testing) echo "Testing" ;;
    stack) echo "Stack" ;;              external-systems) echo "External systems" ;;
    commands) echo "Commands" ;;        known-failures) echo "Known Failures" ;;
    *) return 1 ;;
  esac
}
# H2ID maps a heading to its question, built once: a lookup costs no subshell, and a script that
# runs a hundred times in a test suite is slow on Windows when each run forks a few hundred.
declare -A H2ID=([Purpose]=purpose [Personas]=personas [Principles]=principles [Architecture]=architecture
  [Layout]=layout [Testing]=testing [Stack]=stack ["External systems"]=external-systems [Commands]=commands
  ["Known Failures"]=known-failures)
in_list() { local x="$1"; shift; local y; for y in "$@"; do [ "$x" = "$y" ] && return 0; done; return 1; }
# trim <text> -- sets T to <text> without leading or trailing white space (no subshell).
trim() { T="$1"; T="${T#"${T%%[![:space:]]*}"}"; T="${T%"${T##*[![:space:]]}"}"; }

MODE=check FILE=".sparkle/profile.md" REF="" PRINT_IDS=""
PROV_FILES=()
while [ $# -gt 0 ]; do
  case "$1" in
    --file) [ $# -ge 2 ] && [ -n "$2" ] || die "--file takes a path"; FILE="$2"; shift 2 ;;
    --ref) [ $# -ge 2 ] && [ -n "$2" ] || die "--ref takes a git ref"; REF="$2"; shift 2 ;;
    --print) [ $# -ge 2 ] && [ -n "$2" ] || die "--print takes question ids, comma separated"
             MODE=print; PRINT_IDS="$2"; shift 2 ;;
    --provenance) MODE=prov; shift ;;
    -*) die "unknown flag '$1' — this check takes --file, --ref, --print and --provenance, and has no override flags" ;;
    *) [ "$MODE" = prov ] || die "unexpected argument '$1'"; PROV_FILES+=("$1"); shift ;;
  esac
done
if [ "$MODE" != prov ] && [ "${#PROV_FILES[@]}" -gt 0 ]; then die "files are for --provenance"; fi
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "not a git checkout (run from the repo root)"
SRC_REF="${REF:-HEAD}"
# BUG-521: git reads `<ref>:<path>`, and under Git Bash on Windows a ref with a slash (`feat/x`) makes
# the whole argument look like a path list, which is rewritten before git sees it. A commit id has no
# slash, so the ref is resolved once here and every `git show` and `git rev-parse` below takes the id.
SRC_ID="HEAD"
if [ -n "$REF" ]; then
  SRC_ID=$(git rev-parse --verify --quiet "$REF^{commit}" 2>/dev/null) || die "ref '$REF' not found in this repository"
fi

# ---------------------------------------------------------------------------
# --provenance
# ---------------------------------------------------------------------------
if [ "$MODE" = prov ]; then
  [ "${#PROV_FILES[@]}" -gt 0 ] || PROV_FILES=(".sparkle/profile.md")
  TPL="$SCRIPT_DIR/../templates/profile-template.md"
  [ -f "$TPL" ] || die "no template at $TPL"
  DOCS=()
  while IFS= read -r d; do [ -n "$d" ] && [ -f "$d" ] && DOCS+=("$d"); done < <(profile_docs .)
  for f in "${PROV_FILES[@]}"; do
    [ -f "$f" ] || die "not found: $f"
    printf 'profile-check --provenance: %s\n' "$f"
    awk -v W="$PROV_WORDS" -v PCT="$PROV_PCT" '
      function toks(s, arr) { s = tolower(s); gsub(/[^a-z0-9_]+/, " ", s); return split(s, arr, " ") }
      function rtrim(s) { sub(/[ \t\r]+$/, "", s); return s }
      FILENAME == ARGV[1] { l = rtrim($0); if (l ~ /<[A-Za-z][^<>]*>/) T[l] = 1; next }
      FILENAME != ARGV[ARGC - 1] {
        if (FNR == 1) { wn = 0; delete win }
        n = toks($0, tk)
        for (k = 1; k <= n; k++) {
          win[++wn] = tk[k]
          if (wn >= W) { key = win[wn - W + 1]; for (j = wn - W + 2; j <= wn; j++) key = key " " win[j]; S[key] = 1 }
        }
        next }
      { l = rtrim($0) }
      l ~ /^```/ { fence = !fence; next }
      l == "" { next }
      { total++ }
      !fence && l ~ /^## / { sec = l; sub(/^## +/, "", sec); if (!(sec in seen)) { seen[sec] = 1; ord[++nsec] = sec }; derived = 0; next }
      !fence && l ~ /^#+ / { next }
      l in T { tpl++; next }
      !fence && l ~ /^> (Derived from|Owner-given) / { derived = (l ~ /^> Derived from /); next }
      !fence && l ~ /^\|[-: |]+\|$/ { next }
      sec == "Sources" || sec == "" { next }
      derived { next }
      {
        elig[sec]++; e++
        n = toks(l, tk); hit = 0
        if (n >= W) for (k = 1; k + W - 1 <= n && !hit; k++) {
          key = tk[k]; for (j = k + 1; j <= k + W - 1; j++) key = key " " tk[j]
          if (key in S) hit = 1
        }
        if (hit) { cop[sec]++; c++ }
      }
      END {
        printf "  lines     %d (template %d, copied %d, other %d)\n", total, tpl, c, total - tpl - c
        printf "  template  %d of %d lines (%d%%) are still template text\n", tpl, total, (total ? int(100 * tpl / total) : 0)
        printf "  copied    %d of %d lines (%d%%) in sections that are not derived repeat the project docs\n", c, e, (e ? int(100 * c / e) : 0)
        nf = 0
        for (i = 1; i <= nsec; i++) { s = ord[i]
          if (elig[s] > 0 && 100 * cop[s] > PCT * elig[s]) {
            printf "  FINDING   § %s: %d of %d lines (%d%%) repeat the project docs with no pointer; make it a derived section or say less\n", s, cop[s], elig[s], int(100 * cop[s] / elig[s]); nf++ } }
        if (!nf) print "  findings  none"
      }' "$TPL" "${DOCS[@]+"${DOCS[@]}"}" "$f"
  done
  exit 0
fi

# ---------------------------------------------------------------------------
# read the profile, its sections and its Sources table
# ---------------------------------------------------------------------------
if [ -n "$REF" ]; then
  content=$(git show "$SRC_ID:$FILE" 2>/dev/null) || die "not found at $REF: $FILE"
else
  [ -f "$FILE" ] || die "not found: $FILE"
  content=$(<"$FILE")
fi
mapfile -t LINES <<< "${content//$'\r'/}"
LINES=("" "${LINES[@]}")
N=$((${#LINES[@]} - 1))

SEC_NAME=() SEC_START=() SEC_END=()
fence=0
for ((i = 1; i <= N; i++)); do
  l="${LINES[i]}"
  case "$l" in '```'*) fence=$((1 - fence)); continue ;; esac
  [ "$fence" = 0 ] || continue
  if [[ "$l" == '## '* ]]; then
    trim "${l#\#\# }"
    SEC_NAME+=("$T"); SEC_START+=("$i")
  fi
done
for ((s = 0; s < ${#SEC_NAME[@]}; s++)); do
  if [ $((s + 1)) -lt "${#SEC_NAME[@]}" ]; then SEC_END[s]=$((SEC_START[s + 1] - 1)); else SEC_END[s]=$N; fi
done

# sec_index <name> -- the index of the first section with that name, or 1 (none).
sec_index() { local s; SI=""; for ((s = 0; s < ${#SEC_NAME[@]}; s++)); do [ "${SEC_NAME[s]}" = "$1" ] && { SI="$s"; return 0; }; done; return 1; }

declare -A SSTATE SSRC SCHK SROWS
BAD_ROWS=()
if sec_index Sources; then
  si="$SI"
  for ((i = SEC_START[si] + 1; i <= SEC_END[si]; i++)); do
    l="${LINES[i]}"
    [[ "$l" == '|'* ]] || continue
    IFS='|' read -ra cells <<< "$l"
    trim "${cells[1]:-}"; id="$T"
    [ "$id" = Question ] && continue
    [ -n "$id" ] || { BAD_ROWS+=("(no question)"); continue; }
    [[ "$id" =~ ^:?-+:?$ ]] && continue
    if [ "${#cells[@]}" -ne 5 ]; then BAD_ROWS+=("$id"); continue; fi
    SROWS[$id]=$(( ${SROWS[$id]:-0} + 1 ))
    trim "${cells[2]}"; SSTATE[$id]="$T"
    trim "${cells[3]}"; SSRC[$id]="$T"
    trim "${cells[4]}"; SCHK[$id]="$T"
  done
fi

# split_list <text> -- LIST is <text> split at commas, each item trimmed, empty items left out.
split_list() {
  local part; LIST=()
  IFS=',' read -ra _parts <<< "$1"
  for part in "${_parts[@]+"${_parts[@]}"}"; do trim "$part"; [ -z "$T" ] || LIST+=("$T"); done
}

FAILS=0
fail() { printf 'FAIL %s\n' "$1"; FAILS=$((FAILS + 1)); }
STALE_OUT=()

# check_sources <id> <mode> -- the blobs a row's Checked cell names, against the ref. mode check
# fails a missing path or a derived row with no blob per path (P5); mode print only collects what
# is stale or gone. A moved blob is a STALE line, never a failure.
check_sources() {
  local id="$1" mode="$2" state="${SSTATE[$1]:-}" k full want
  local srcs chks
  [ "$state" = value ] || [ "$state" = derived ] || return 0
  split_list "${SSRC[$id]:-}"; srcs=("${LIST[@]+"${LIST[@]}"}")
  split_list "${SCHK[$id]:-}"; chks=("${LIST[@]+"${LIST[@]}"}")
  if [[ "${SCHK[$id]:-}" != *blob* ]]; then
    [ "$state" = derived ] && [ "$mode" = check ] && fail "P5 $id: a derived row's Checked cell must hold a 'blob <12 hex>' for each source path"
    return 0
  fi
  if [ "${#srcs[@]}" -ne "${#chks[@]}" ]; then
    [ "$mode" = check ] && fail "P5 $id: ${#srcs[@]} source path(s) but ${#chks[@]} blob(s) in Checked — one blob per path, in the same order"
    return 0
  fi
  for ((k = 0; k < ${#srcs[@]}; k++)); do
    if ! [[ "${chks[k]}" =~ ^blob\ ([0-9a-f]{12})$ ]]; then
      [ "$mode" = check ] && fail "P5 $id: '${chks[k]}' is not 'blob <12 hex>'"
      continue
    fi
    want="${BASH_REMATCH[1]}"
    if ! full=$(git rev-parse --verify -q "$SRC_ID:${srcs[k]}" 2>/dev/null); then
      if [ "$mode" = check ]; then fail "P5 $id: ${srcs[k]} does not exist at $SRC_REF"; else STALE_OUT+=("STALE $id ${srcs[k]}"); fi
      continue
    fi
    [ "${full:0:12}" = "$want" ] || STALE_OUT+=("STALE $id ${srcs[k]}")
  done
}

# ---------------------------------------------------------------------------
# --print
# ---------------------------------------------------------------------------
if [ "$MODE" = print ]; then
  IFS=',' read -ra want_ids <<< "$PRINT_IDS"
  for id in "${want_ids[@]}"; do
    trim "$id"; heading_of "$T" >/dev/null || die "unknown question id '$T' (ids: ${IDS[*]})"
  done
  for id in "${want_ids[@]}"; do trim "$id"; check_sources "$T" print; done
  [ "${#STALE_OUT[@]}" -eq 0 ] || printf '%s\n' "${STALE_OUT[@]}"
  first=1
  for id in "${want_ids[@]}"; do
    trim "$id"; h="$(heading_of "$T")"
    sec_index "$h" || continue
    si="$SI"
    [ "$first" = 1 ] || echo
    first=0
    last="${SEC_END[si]}"
    while [ "$last" -gt "${SEC_START[si]}" ] && [ -z "${LINES[last]//[[:space:]]/}" ]; do last=$((last - 1)); done
    for ((i = SEC_START[si]; i <= last; i++)); do printf '%s\n' "${LINES[i]}"; done
  done
  exit 0
fi

# ---------------------------------------------------------------------------
# the check
# ---------------------------------------------------------------------------

# P1 shape
first_nb=""
for ((i = 1; i <= N; i++)); do [ -n "${LINES[i]//[[:space:]]/}" ] && { first_nb="${LINES[i]}"; break; }; done
[ "$first_nb" = "# Project profile" ] || fail "P1 shape: the first line must be '# Project profile'"
fmt=0
for ((i = 1; i <= N; i++)); do [[ "${LINES[i]}" =~ ^\<!--\ sparkle:profile\ [0-9]+\  ]] && { fmt=1; break; }; done
[ "$fmt" = 1 ] || fail "P1 shape: no '<!-- sparkle:profile N · format: templates/profile-template.md · checked by scripts/profile-check.sh -->' comment"
nsrc=0; for n in "${SEC_NAME[@]+"${SEC_NAME[@]}"}"; do [ "$n" = Sources ] && nsrc=$((nsrc + 1)); done
[ "$nsrc" = 1 ] || fail "P1 shape: expected one '## Sources' section, found $nsrc"

# P2 questions, P3 states
for r in "${BAD_ROWS[@]+"${BAD_ROWS[@]}"}"; do fail "P2 questions: the Sources row for '$r' does not have four columns (Question, State, Source, Checked)"; done
for id in "${IDS[@]}"; do
  case "${SROWS[$id]:-0}" in
    0) fail "P2 questions: '$id' has no row in ## Sources" ;;
    1) ;;
    *) fail "P2 questions: '$id' has ${SROWS[$id]} rows in ## Sources, expected one" ;;
  esac
done
for id in "${!SROWS[@]}"; do in_list "$id" "${IDS[@]}" || fail "P2 questions: '$id' in ## Sources is not a question (${IDS[*]})"; done
for id in "${IDS[@]}"; do
  [ -n "${SSTATE[$id]+x}" ] || continue
  in_list "${SSTATE[$id]}" "${STATES[@]}" || fail "P3 states: '$id' has state '${SSTATE[$id]}', expected one of ${STATES[*]}"
done

# P4 sections
declare -A SECIDX
for ((s = 0; s < ${#SEC_NAME[@]}; s++)); do
  name="${SEC_NAME[s]}"
  [ "$name" = Sources ] && continue
  id="${H2ID[$name]:-}"
  if [ -z "$id" ]; then fail "P4 sections: '## $name' (line ${SEC_START[s]}) is not a section of the format"; continue; fi
  if [ -n "${SECIDX[$id]+x}" ]; then fail "P4 sections: '## $name' appears twice"; continue; fi
  SECIDX[$id]=$s
done
declare -A MARKER
for id in "${IDS[@]}"; do
  state="${SSTATE[$id]:-}"
  [ -n "$state" ] || continue
  in_list "$state" "${STATES[@]}" || continue
  has=0; [ -n "${SECIDX[$id]+x}" ] && has=1
  case "$state" in
    value|derived|owner)
      [ "$has" = 1 ] || { fail "P4 sections: '$id' is $state, so ## $(heading_of "$id") must exist"; continue; } ;;
    gap|none)
      [ "$has" = 0 ] || fail "P4 sections: '$id' is $state, so ## $(heading_of "$id") must be left out" ;;
  esac
  if [ "$id" = commands ] || [ "$id" = known-failures ]; then
    case "$state" in derived|owner) fail "P4 sections: '$id' is Sparkle's own value, not $state: use value, gap or none" ;; esac
  fi
  [ "$has" = 1 ] || continue
  s="${SECIDX[$id]}"
  m=0
  for ((i = SEC_START[s] + 1; i <= SEC_END[s]; i++)); do
    [ -n "${LINES[i]//[[:space:]]/}" ] && { m=$i; break; }
  done
  ml=""; [ "$m" != 0 ] && ml="${LINES[m]}"
  case "$state" in
    derived)
      if [[ "$ml" == '> Derived from '* ]]; then
        rest="${ml#> Derived from }"; listed="${rest%% — *}"
        split_list "$listed"; a="${LIST[*]}"; split_list "${SSRC[$id]}"; b="${LIST[*]}"
        [ "$a" = "$b" ] || fail "P4 sections: ## $(heading_of "$id") says it is derived from '$listed' but its Sources row says '${SSRC[$id]}'"
        MARKER[$id]=$m
      else fail "P4 sections: ## $(heading_of "$id") is derived, so its first line must be '> Derived from <paths> — re-run /sparkle:ignite to refresh; edit the source, not this.'"; fi ;;
    owner)
      if [[ "$ml" =~ ^\>\ Owner-given\ ([0-9]{4}-[0-9]{2}-[0-9]{2})\ —\  ]]; then
        [ "${BASH_REMATCH[1]}" = "${SCHK[$id]}" ] || fail "P4 sections: ## $(heading_of "$id") says owner-given ${BASH_REMATCH[1]} but its Sources row says '${SCHK[$id]}'"
        MARKER[$id]=$m
      else fail "P4 sections: ## $(heading_of "$id") is owner-given, so its first line must be '> Owner-given <YYYY-MM-DD> — no project doc holds this; edit it here.'"; fi ;;
    value)
      case "$ml" in '> Derived from '*|'> Owner-given '*) fail "P4 sections: ## $(heading_of "$id") is value (read from the code), so it carries no derived or owner marker" ;; esac ;;
  esac
done

# P5 sources
for id in "${IDS[@]}"; do check_sources "$id" check; done

# P6 gaps
for id in "${IDS[@]}"; do
  [ "${SSTATE[$id]:-}" = gap ] || continue
  if [ "${SSRC[$id]}" != "$GAPS_FILE" ]; then fail "P6 gaps: '$id' is a gap, so its Source must be $GAPS_FILE (it says '${SSRC[$id]}')"; continue; fi
  if [ -n "$REF" ]; then gaps=$(git show "$SRC_ID:$GAPS_FILE" 2>/dev/null) || gaps=""; else gaps=$(cat "$GAPS_FILE" 2>/dev/null) || gaps=""; fi
  [ -n "$gaps" ] || { fail "P6 gaps: '$id' is a gap but $GAPS_FILE does not exist or is empty"; continue; }
  printf '%s\n' "$gaps" | tr -d '\r' | grep -Eq "^[[:space:]]*[-*][[:space:]]+${BT}?${id}${BT}?([[:space:]:]|\$|—)" \
    || fail "P6 gaps: $GAPS_FILE has no bullet for '$id'"
done

# P7 commands
if [ "${SSTATE[commands]:-}" = value ] && [ -n "${SECIDX[commands]+x}" ]; then
  s="${SECIDX[commands]}"
  declare -A SEEN_CMD
  subs=0; cur=""; blocks=0; nones=0; cmds=0; rep=0; infence=0
  # flush_sub -- judge the subsection that just ended.
  flush_sub() {
    [ -n "$cur" ] || return 0
    if [ "$infence" = 1 ]; then fail "P7 commands: ### $cur has a fence that never closes"; fi
    if [ $((blocks + nones)) -ne 1 ]; then
      fail "P7 commands: ### $cur needs exactly one fenced block or exactly one 'None: <reason>' line (found $blocks block(s), $nones None line(s))"
    elif [ "$blocks" = 1 ]; then
      if [ "$cmds" -lt 1 ]; then fail "P7 commands: ### $cur has a block with no command line (comments and placeholders do not count)"
      elif { [ "$cur" = Evals ] || [ "$cur" = Latency ]; } && [ "$cmds" -ne 1 ]; then
        fail "P7 commands: ### $cur needs exactly one command line (found $cmds)"
      fi
      [ "$cur" != Coverage ] || [ "$rep" = 1 ] || fail "P7 commands: ### Coverage has a block but no 'Report: <path>' line"
    fi
  }
  for ((i = SEC_START[s] + 1; i <= SEC_END[s]; i++)); do
    l="${LINES[i]}"
    if [ "$infence" = 0 ] && [[ "$l" == '### '* ]]; then
      flush_sub
      trim "${l#\#\#\# }"; cur="$T"; blocks=0; nones=0; cmds=0; rep=0; infence=0
      if ! in_list "$cur" "${COMMAND_NAMES[@]}"; then fail "P7 commands: '### $cur' is not a command (${COMMAND_NAMES[*]})"; fi
      [ -z "${SEEN_CMD[$cur]+x}" ] || fail "P7 commands: '### $cur' appears twice"
      SEEN_CMD[$cur]=1; subs=$((subs + 1))
      continue
    fi
    [ -n "$cur" ] || continue
    case "$l" in
      '```'*) if [ "$infence" = 0 ]; then infence=1; blocks=$((blocks + 1)); else infence=0; fi; continue ;;
    esac
    if [ "$infence" = 1 ]; then
      if ! [[ "$l" =~ ^[[:space:]]*(#|$) ]] && ! profile_is_placeholder "$l"; then cmds=$((cmds + 1)); fi
      # A command is run as written, so a <placeholder> in it is a shell error. Test is the
      # exception: build fills its file list in.
      if [ "$cur" != Test ] && [[ "$l" =~ $ANGLE_PLACEHOLDER_RE ]]; then
        fail "P8 filler: line $i, in ### $cur, holds a <placeholder>: write the command as it runs"
      fi
    else
      [[ "$l" == 'None:'* ]] && nones=$((nones + 1))
      [[ "$l" =~ ^Report:\ +[^[:space:]] ]] && rep=1
    fi
  done
  flush_sub
  [ "$subs" -gt 0 ] || fail "P7 commands: ## Commands has no ### subsection"
fi

# P8 filler
fence=0
for ((i = 1; i <= N; i++)); do
  l="${LINES[i]}"
  case "$l" in '```'*) fence=$((1 - fence)); continue ;; esac
  low="${l,,}"
  if [[ " $low " =~ to\ be\ determined ]] || [[ " $low " =~ [^a-z]tbd[^a-z] ]] || [[ " $low " =~ [^a-z]n/a[^a-z] ]] || [[ "$low" == *'**assessed**'* ]]; then
    fail "P8 filler: line $i holds template filler (To be determined, TBD, N/A or **Assessed**)"
    continue
  fi
  if [ "$fence" = 1 ]; then
    [[ "$l" =~ ^[[:space:]]*\[[^[:space:]][^]]*\][[:space:]]*$ ]] && fail "P8 filler: line $i is a [placeholder] command"
    continue
  fi
  stripped="$l"
  while [[ "$stripped" =~ ^(.*)\`[^\`]*\`(.*)$ ]]; do stripped="${BASH_REMATCH[1]}${BASH_REMATCH[2]}"; done
  if [[ "$stripped" =~ \[[^]\ ][^]]*\]([^\(]|$) ]]; then fail "P8 filler: line $i holds a [bracketed placeholder]"; fi
done

# P10 secrets: the patterns hooks/secrets-scan-guard.sh blocks a commit for, over every line, so
# a credential the explorer copied fails here and not at ignite's commit.
# One grep per pattern over the whole file, not one per line; the first pattern to match a line
# names it, as match_label does.
declare -A SECRET_AT
while IFS=$'\t' read -r label regex; do
  [ -n "$label" ] || continue
  while IFS=: read -r ln _; do [ -n "${SECRET_AT[$ln]+x}" ] || SECRET_AT[$ln]=$label
  done < <(printf '%s\n' "${LINES[@]:1}" | grep -nE -- "$regex" 2>/dev/null)
done <<< "$CASE_SENSITIVE_PATTERNS"
while IFS=: read -r ln _; do [ -n "${SECRET_AT[$ln]+x}" ] || SECRET_AT[$ln]="Generic secret-looking assignment"
done < <(printf '%s\n' "${LINES[@]:1}" | grep -niE -- "$GENERIC_SECRET_RE" 2>/dev/null)
for ln in $(printf '%s\n' "${!SECRET_AT[@]}" | sort -n); do
  fail "P10 secrets: line $ln holds a credential (${SECRET_AT[$ln]}): name where it lives, an environment variable or the file, never its value"
done

# P9 size
for id in "${IDS[@]}"; do
  case "${SSTATE[$id]:-}" in derived|owner) ;; *) continue ;; esac
  [ -n "${SECIDX[$id]+x}" ] || continue
  s="${SECIDX[$id]}"; body=0
  for ((i = SEC_START[s] + 1; i <= SEC_END[s]; i++)); do
    [ -n "${LINES[i]//[[:space:]]/}" ] || continue
    [ "$i" = "${MARKER[$id]:-0}" ] && continue
    body=$((body + 1))
  done
  [ "$body" -le "$MAX_SECTION" ] || fail "P9 size: ## $(heading_of "$id") has $body body lines, at most $MAX_SECTION"
done
[ "$N" -le "$MAX_FILE" ] || fail "P9 size: the profile has $N lines, at most $MAX_FILE"

if [ "${#STALE_OUT[@]}" -gt 0 ]; then printf '%s\n' "${STALE_OUT[@]}"; fi
if [ "$FAILS" -gt 0 ]; then
  printf 'profile-check: FAIL — %d problem(s) in %s\n' "$FAILS" "$FILE"
  exit 1
fi
if [ "${#STALE_OUT[@]}" -gt 0 ]; then
  printf 'profile-check: PASS — %s (%d stale source(s): re-run /sparkle:ignite)\n' "$FILE" "${#STALE_OUT[@]}"
else
  printf 'profile-check: PASS — %s\n' "$FILE"
fi
exit 0
