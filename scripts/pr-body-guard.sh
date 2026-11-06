#!/usr/bin/env bash
# Deterministic PR-body gate for context/pr-conventions.md § 1.
#
# Pass/fail is THIS SCRIPT'S EXIT CODE — never an LLM judgment. Whoever opens
# the PR runs this and obeys the exit code; it does not decide.
#
# Usage:
#   pr-body-guard.sh [--require-trust-package] <body-file> [base-ref]
#     <body-file>   path to the markdown body about to be published
#     base-ref      what the branch is diffed against (default: origin/HEAD, then main)
#
#   --require-trust-package  adds B4 (the trust package, ROADMAP.md Phase 62). This
#     is MODE SELECTION, not an override — it adds a check, never removes one.
#     /sparkle:close always passes it; a hand-written PR on this repo does not, which
#     keeps the rest of this gate § 1-universal. Same category as commit-guard's
#     --expect. There is otherwise NO override/skip flag: a gate the caller can
#     self-waive is not a gate. Same rule as scripts/commit-guard.sh.
#
# The body has three sections — Intent, Story, Verification — and nothing here
# checks their prose. What it checks is structural: are they present, is a
# breaking claim backed by a version bump, is there a dead session link. Those
# are facts, not opinions, so failing closed on them (B*) is safe. Everything
# else is a WARNING (W*) and never fails the gate: a check that blocks a
# teammate's hand-written body on formatting is a check that gets disabled.
#
# BLOCKING checks (B*):
#   B1 mandatory       Intent, Story, Verification are present and non-empty
#   B2 no-session-link no claude.ai/code/session_ URL (account-gated: dead for
#                      every reviewer but the author)
#   B3 breaking-bump   a body claiming a breaking change carries a version bump
#                      in the diff
#   B4 trust-package   (only with --require-trust-package) a non-empty
#                      "## Trust package" section carrying a non-empty
#                      "### Not covered" subsection
#
# WARNING checks (W*):
#   W1 no-empty        no heading with nothing under it
#   W2 unfilled        no template placeholder left in (<what>, TODO)
#
# Exit 0 = PASS (warnings may have printed), 1 = FAIL, 2 = usage/error.
#
# PERFORMANCE: text matching uses bash built-ins ([[ ]], parameter expansion)
# rather than `printf | grep` pipelines — see the CHANGELOG entry for why that
# matters on Windows, where process creation is expensive and this gate runs
# on every PR.

set -uo pipefail
shopt -s nocasematch   # bash 3.2-compatible case-insensitive [[ ]] matching

die() { printf 'pr-body-guard: %s\n' "$1" >&2; exit 2; }

# --require-trust-package is MODE SELECTION, not an override: it adds a check
# (B4), it never removes one. /sparkle:close always passes it; a hand-written PR
# on this repo does not, which is what keeps the rest of this gate § 1-universal.
# Same category as commit-guard's --expect.
REQUIRE_TRUST_PACKAGE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --require-trust-package) REQUIRE_TRUST_PACKAGE=1; shift ;;
    --*) die "unknown flag '$1' — the only flag is --require-trust-package, and this gate has no override flags" ;;
    *) break ;;
  esac
done

BODY="${1:-}"
BASE="${2:-}"

case "$BODY" in
  -*) die "unknown flag '$BODY' — this gate has no override flags" ;;
  "") die "usage: pr-body-guard.sh [--require-trust-package] <body-file> [base-ref]" ;;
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

# Right-trim heading lines for the same reason. `## Intent ` — one trailing
# space — is legal markdown, renders identically, and is invisible in every
# editor, but B1 and section_of both compared the whole line for equality, so
# it read as a MISSING section and failed the body. A blocking gate with no
# override that fires on legal input is unusable (BUG-07, ROADMAP.md Phase 54).
# Only headings are normalised: body text is matched by other checks that have
# no reason to want it rewritten. Command substitution strips the trailing
# newline, which is exactly what `TEXT=$(<"$BODY")` above already did.
TEXT=$(while IFS= read -r _line; do
  case "$_line" in
    "## "*) while [[ $_line == *[[:space:]] ]]; do _line=${_line%[[:space:]]}; done ;;
  esac
  printf '%s\n' "$_line"
done <<< "$TEXT")

# VISIBLE is the body as a reader sees it: every HTML comment removed, across
# lines. B1, B4 and W1 judge whether a section has CONTENT, and a comment is not
# content -- but they only skipped a line that itself began with `<!--` or `-->`,
# so the inner lines of a multi-line comment counted as prose. The repo's own
# .github/pull_request_template.md puts a four-line comment under `## Intent`,
# and an untouched template therefore passed B1 (bug hunt 2026-09-27, BUG-69).
# B2 and W2 keep reading TEXT: a session link or a placeholder inside a comment
# is still published in the body's source.
VISIBLE=$(printf '%s\n' "$TEXT" | awk '
  { line = $0; out = ""
    while (line != "") {
      if (inc) { i = index(line, "-->"); if (!i) { line = ""; break }; line = substr(line, i + 3); inc = 0 }
      else     { i = index(line, "<!--"); if (!i) { out = out line; line = ""; break }; out = out substr(line, 1, i - 1); line = substr(line, i + 4); inc = 1 }
    }
    print out }')

fails=0
warns=0
fail() { printf 'FAIL  %s: %s\n' "$1" "$2"; fails=$((fails + 1)); }
warn() { printf 'WARN  %s: %s\n' "$1" "$2"; warns=$((warns + 1)); }
pass() { printf 'ok    %s: %s\n' "$1" "$2"; }

# section_of <heading> — the lines under "## <heading>", to the next "## ",
# read from VISIBLE (comments removed).
section_of() {
  local want="$1" out="" inside=0 line
  while IFS= read -r line; do
    if [[ $line == "## "* ]]; then
      if [[ $line == "## $want" ]]; then inside=1; else inside=0; fi
      continue
    fi
    [ "$inside" -eq 1 ] && out+="$line"$'\n'
  done <<< "$VISIBLE"
  printf '%s' "$out"
}

# --- B1 mandatory sections present and non-empty ----------------------------
missing_or_empty=""
for s in Intent Story Verification; do
  if [[ $'\n'$VISIBLE$'\n' != *$'\n'"## $s"$'\n'* ]]; then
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
  fail B1 "mandatory section(s):$missing_or_empty"
else
  pass B1 "Intent, Story, Verification all present and non-empty"
fi

# --- B4 the trust package (only with --require-trust-package) ----------------
# The trust package (ROADMAP.md Phase 62, context/pr-conventions.md § 2.7) is a
# generated evidence section /sparkle:close assembles from the task file's Trust
# Ledger. Two facts, not opinions: the section is present and non-empty, and it
# carries a non-empty "### Not covered" subsection — a package that lists only
# green is an advert (Phase 62), so an empty "not covered" is treated as suspect.
if [ "$REQUIRE_TRUST_PACKAGE" -eq 1 ]; then
  tp=$(section_of "Trust package")
  tp_stripped=""
  while IFS= read -r line; do
    case "$line" in ""|"<!--"*|"-->"*|"### "*) continue ;; esac
    tp_stripped+="${line//[[:space:]]/}"
  done <<< "$tp"
  if [[ $'\n'$VISIBLE$'\n' != *$'\n'"## Trust package"$'\n'* ]]; then
    fail B4 "no '## Trust package' section (required by --require-trust-package)"
  elif [ -z "$tp_stripped" ]; then
    fail B4 "'## Trust package' is empty apart from subheadings"
  else
    # "### Not covered", to the next "### " or "## ", inside the trust package
    # only: one under any other heading used to satisfy B4 (bug hunt 2026-11-06,
    # BUG-114).
    nc=""; inside_nc=0
    while IFS= read -r line; do
      case "$line" in
        "## "*) inside_nc=0; continue ;;
        "### "*) if [[ $line == "### Not covered" ]]; then inside_nc=1; else inside_nc=0; fi; continue ;;
        ""|"<!--"*|"-->"*) continue ;;
      esac
      [ "$inside_nc" -eq 1 ] && nc+="${line//[[:space:]]/}"
    done <<< "$tp"
    if [ -z "$nc" ]; then
      fail B4 "'## Trust package' has no non-empty '### Not covered' subsection — a package that lists only green is an advert"
    else
      pass B4 "trust package present with a non-empty '### Not covered'"
    fi
  fi
fi

# --- B2 no account-gated session link ---------------------------------------
# Matches only an actual link (a scheme immediately before the host), not
# incidental prose that mentions the pattern — a changelog entry or a PR
# explaining why the link is banned must not itself trip this check. Same
# precedent as B3's bolded-callout narrowing below.
if [[ $TEXT == *"://claude.ai/code/session_"* ]]; then
  fail B2 "session URL present — account-gated, so it is a dead link for every reviewer but the author"
else
  pass B2 "no session link"
fi

# --- B3 a breaking claim carries a version bump ------------------------------
# Matches the bolded callout § 1.2 specifies ("**Breaking**: ..."), and the other
# bold spellings of it ("**Breaking:** ...", "**Breaking change**: ..."), which
# used to pass with no bump (bug hunt 2026-11-06, BUG-110) -- not any
# incidental use of the word in prose — a Story beat describing risk/breaking
# status as "a pure function of the diff" must not itself trip this check.
#
# Scoped to .claude-plugin/plugin.json specifically -- CLAUDE.md's "Updating
# the Plugin" section requires THAT file's own version field to move. Scanning
# every touched *.json for any added "version" substring let an unrelated
# bump (a package-lock.json dependency, a fixture) satisfy this check without
# the plugin's real version stamp ever moving (bug hunt 2026-09-26, BUG-56).
#
# --no-color --no-ext-diff: with a repo's `color.ui = always` every added line
# started with a colour code, so a real bump failed this gate (BUG-118).
B3_RE='\*\*[[:space:]]*breaking([[:space:]]+changes?)?[[:space:]]*[:.!]?[[:space:]]*\*\*'
if [[ $TEXT =~ $B3_RE ]]; then
  if git diff --no-color --no-ext-diff "$BASE"...HEAD -- '.claude-plugin/plugin.json' 2>/dev/null | grep -qE '^\+.*"version"'; then
    pass B3 "breaking change carries a version bump"
  else
    fail B3 "body claims a breaking change but no \"version\" bump appears in .claude-plugin/plugin.json's diff"
  fi
fi

# --- W1 headings with nothing under them -------------------------------------
empty_heads=""; head_now=""; seen=0
while IFS= read -r line; do
  if [[ $line == "## "* ]]; then
    [ -n "$head_now" ] && [ "$seen" -eq 0 ] && empty_heads+="${head_now}; "
    head_now="${line:3}"; seen=0; continue
  fi
  [ -n "$line" ] && [ -n "$head_now" ] && seen=1
done <<< "$VISIBLE"
[ -n "$head_now" ] && [ "$seen" -eq 0 ] && empty_heads+="${head_now}; "
[ -n "$empty_heads" ] && warn W1 "heading(s) with no content: ${empty_heads%; }"

# --- W2 template placeholders left unfilled -----------------------------------
# `shopt -s nocasematch` is set once at the top of this file for the checks that
# genuinely want it, and leaked here: the ordinary English word "todo" in prose
# matched the "TODO" placeholder and warned about an unfilled template
# (BUG-08, ROADMAP.md Phase 54). A placeholder is a literal token — match it
# case-sensitively, then restore the option for anything below.
shopt -u nocasematch
for ph in "<what>" "<link>" "<claim>" "<command>" "TODO"; do
  if [[ $TEXT == *"$ph"* ]]; then
    warn W2 "unfilled template placeholder(s) remain — first: $ph"
    break
  fi
done
shopt -s nocasematch

printf '\n'
if [ "$fails" -gt 0 ]; then
  printf 'VERDICT: FAIL (%d blocking, %d warning)\n' "$fails" "$warns"
  exit 1
fi
printf 'VERDICT: PASS (%d warning)\n' "$warns"
exit 0
