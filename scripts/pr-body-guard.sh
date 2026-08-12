#!/usr/bin/env bash
# Deterministic PR-body gate for context/pr-conventions.md § 1.
#
# Pass/fail is THIS SCRIPT'S EXIT CODE — never an LLM judgment. Whoever opens
# the PR runs this and obeys the exit code; it does not decide.
#
# Usage:
#   pr-body-guard.sh <body-file> [base-ref]
#     <body-file>   path to the markdown body about to be published
#     base-ref      what the branch is diffed against (default: origin/HEAD, then main)
#
# There is deliberately NO override/skip flag: a gate the caller can self-waive
# is not a gate. Same rule as scripts/commit-guard.sh.
#
# BLOCKING checks (B*) are facts about the repository — not opinions, so failing
# closed on them is safe:
#   B1 risk-class      declared additive|mutating agrees with git diff --name-status
#   B2 mandatory       "Start here", "Proof", "Limits" are present and non-empty
#   B3 no-session-link no claude.ai/code/session_ URL (account-gated: dead for every
#                      reviewer but the author)
#   B4 breaking-bump   a body declaring breaking/major carries a version bump in the diff
#
# WARNING checks (W*) are about human judgment. They print and do not fail: a gate
# that blocks a teammate's hand-written body on formatting is a gate that gets
# disabled, and then B1-B4 go with it.
#   W1 bounds          <=3 Scrutinize items, <=3 Decisions items, <=2500 chars uncollapsed
#   W2 no-placeholder  no "None"/"N/A"-only section (omit the section instead)
#   W3 no-empty        no heading with nothing under it
#   W4 unfilled        no template placeholder left in (<what>, <link>, TODO)
#
# Exit 0 = PASS (warnings may have printed), 1 = FAIL, 2 = usage/error.
#
# PERFORMANCE: text matching uses bash built-ins ([[ ]], parameter expansion)
# rather than `printf | grep` pipelines. The first version spawned ~45
# subprocesses and took ~930ms per run on Windows, where process creation is
# expensive. This gate runs on every PR and 24 times inside the test suite; a
# slow gate is a gate people route around. Keep new checks built-in.

set -uo pipefail
shopt -s nocasematch   # bash 3.2-compatible case-insensitive [[ ]] matching

BODY="${1:-}"
BASE="${2:-}"

die() { printf 'pr-body-guard: %s\n' "$1" >&2; exit 2; }

case "$BODY" in
  -*) die "unknown flag '$BODY' — this gate has no override flags" ;;
  "") die "usage: pr-body-guard.sh <body-file> [base-ref]" ;;
esac
[ -f "$BODY" ] || die "body file not found: $BODY"
[ $# -le 2 ] || die "too many arguments (got $#, expected at most 2)"

git rev-parse --git-dir >/dev/null 2>&1 || die "not inside a git repository"

if [ -z "$BASE" ]; then
  BASE=$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null) || BASE=""
  [ -n "$BASE" ] || { git rev-parse --verify --quiet main >/dev/null 2>&1 && BASE=main; }
  [ -n "$BASE" ] || die "cannot infer base ref — pass one explicitly"
fi
git rev-parse --verify --quiet "$BASE" >/dev/null 2>&1 || die "base ref not found: $BASE"

# Read once. Strip CR so a body authored on Windows does not fail every match —
# the same invisible-character failure mode commit-guard's anchor bug had.
TEXT=$(<"$BODY")
TEXT=${TEXT//$'\r'/}

# VISIBLE = what the reviewer sees before clicking anything. Bounds and
# placeholder checks apply to this, not to collapsed background material.
VISIBLE=""
_collapsed=0
while IFS= read -r _line; do
  case "$_line" in
    *"<details>"*)  _collapsed=1; continue ;;
    *"</details>"*) _collapsed=0; continue ;;
  esac
  [ "$_collapsed" -eq 0 ] && VISIBLE+="$_line"$'\n'
done <<< "$TEXT"

fails=0
warns=0
fail() { printf 'FAIL  %s: %s\n' "$1" "$2"; fails=$((fails + 1)); }
warn() { printf 'WARN  %s: %s\n' "$1" "$2"; warns=$((warns + 1)); }
pass() { printf 'ok    %s: %s\n' "$1" "$2"; }

# section_of <heading> — the lines under "## <heading>", to the next "## ".
# Pure bash: this replaced an awk pipeline that cost two spawns per call.
section_of() {
  local want="$1" out="" inside=0 line
  while IFS= read -r line; do
    if [[ $line == "## "* ]]; then
      if [[ $line == "## $want" ]]; then inside=1; else inside=0; fi
      continue
    fi
    [ "$inside" -eq 1 ] && out+="$line"$'\n'
  done <<< "$TEXT"
  printf '%s' "$out"
}

# --- B1 risk class matches the diff -----------------------------------------
# Any rename, delete, or modification of a pre-existing file is mutating; only
# additions are additive. A pure function of the diff, so two reviewers would
# always agree — which is exactly why it is a check and not a judgment.
ACTUAL=additive
while IFS= read -r st; do
  case "${st:0:1}" in R|D|M) ACTUAL=mutating; break ;; esac
done < <(git diff --name-status "$BASE"...HEAD 2>/dev/null)

# The declaration is read from the HEADER LINE ONLY — the first non-blank line.
# Scanning the whole body was wrong: any prose mention of "mutating" (e.g. a
# Decisions bullet discussing the additive/mutating derivation) set the class,
# so a body whose header said "additive" was silently read as "mutating" and
# agreed with a mutating diff by accident. Found by running this gate on its
# own PR body.
HEADER=""
while IFS= read -r line; do
  [ -n "${line//[[:space:]]/}" ] && { HEADER="$line"; break; }
done <<< "$TEXT"

DECLARED=""
if [[ $HEADER == *mutating* ]]; then
  DECLARED=mutating
elif [[ $HEADER == *additive* ]]; then
  DECLARED=additive
fi

if [ -z "$DECLARED" ]; then
  fail B1 "header line declares no risk class — expected '$ACTUAL' (from git diff --name-status $BASE...HEAD)"
elif [ "$DECLARED" != "$ACTUAL" ]; then
  fail B1 "body says '$DECLARED' but the diff is '$ACTUAL' (git diff --name-status $BASE...HEAD)"
else
  pass B1 "risk class '$ACTUAL' agrees with the diff"
fi

# --- B2 mandatory sections present and non-empty ----------------------------
missing_or_empty=""
for s in "Start here" "Proof" "Limits"; do
  if [[ $'\n'$TEXT$'\n' != *$'\n'"## $s"$'\n'* ]]; then
    missing_or_empty+=" $s(missing)"
    continue
  fi
  stripped=""
  while IFS= read -r line; do
    case "$line" in ""|"<!--"*|"-->"*) continue ;; esac
    stripped+="${line//[[:space:]]/}"
  done <<< "$(section_of "$s")"
  [ -z "$stripped" ] && missing_or_empty+=" $s(empty)"
done
if [ -n "$missing_or_empty" ]; then
  fail B2 "mandatory section(s):$missing_or_empty"
else
  pass B2 "Start here, Proof, Limits all present and non-empty"
fi

# --- B3 no account-gated session link ---------------------------------------
if [[ $TEXT == *"claude.ai/code/session_"* ]]; then
  fail B3 "session URL present — account-gated, so it is a dead link for every reviewer but the author"
else
  pass B3 "no session link"
fi

# --- B4 a breaking claim carries a version bump ------------------------------
if [[ $TEXT == *breaking* ]]; then
  if git diff "$BASE"...HEAD -- '*.json' 2>/dev/null | grep -qE '^\+.*"version"'; then
    pass B4 "breaking change carries a version bump"
  else
    fail B4 "body claims a breaking change but no \"version\" bump appears in the diff"
  fi
fi

# --- W1 bounds ---------------------------------------------------------------
[ "${#VISIBLE}" -gt 2500 ] && \
  warn W1 "uncollapsed body is ${#VISIBLE} chars (bound 2500) — longer descriptions correlate with slower reviews"
for s in Scrutinize Decisions; do
  n=0
  while IFS= read -r line; do
    case "$line" in [-*]" "*) n=$((n + 1)) ;; esac
  done <<< "$(section_of "$s")"
  [ "$n" -gt 3 ] && warn W1 "$s has $n items (bound 3)"
done

# --- W2 placeholder text where the section should have been deleted ----------
while IFS= read -r line; do
  line="${line#"${line%%[![:space:]]*}"}"          # ltrim
  line="${line%"${line##*[![:space:]]}"}"          # rtrim
  line="${line#[-*] }"
  case "$line" in
    None|None.|N/A|N/A.|NA|NA.)
      warn W2 "a section says None/N/A — delete the section instead; an always-present section trains the reader to skip it"
      break ;;
  esac
done <<< "$VISIBLE"

# --- W3 headings with nothing under them -------------------------------------
empty_heads=""; head_now=""; seen=0
while IFS= read -r line; do
  if [[ $line == "## "* ]]; then
    [ -n "$head_now" ] && [ "$seen" -eq 0 ] && empty_heads+="${head_now}; "
    head_now="${line:3}"; seen=0; continue
  fi
  [ -n "$line" ] && [ -n "$head_now" ] && seen=1
done <<< "$TEXT"
[ -n "$head_now" ] && [ "$seen" -eq 0 ] && empty_heads+="${head_now}; "
[ -n "$empty_heads" ] && warn W3 "heading(s) with no content: ${empty_heads%; }"

# --- W4 template placeholders left unfilled -----------------------------------
for ph in "<what>" "<link>" "<the choice>" "<claim>" "<command>" "<one-line consequence>" "TODO"; do
  if [[ $VISIBLE == *"$ph"* ]]; then
    warn W4 "unfilled template placeholder(s) remain — first: $ph"
    break
  fi
done

printf '\n'
if [ "$fails" -gt 0 ]; then
  printf 'VERDICT: FAIL (%d blocking, %d warning)\n' "$fails" "$warns"
  exit 1
fi
printf 'VERDICT: PASS (%d warning)\n' "$warns"
exit 0
