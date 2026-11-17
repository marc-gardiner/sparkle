#!/usr/bin/env bash
# Deterministic PR-body gate for context/pr-conventions.md § Universal rules.
#
# Pass/fail is THIS SCRIPT'S EXIT CODE — never an LLM judgment. Whoever opens
# the PR runs this and obeys the exit code; it does not decide.
#
# Usage:
#   pr-body-guard.sh [--require-trust-package] [--task <task-file>] <body-file> [base-ref]
#     <body-file>   path to the markdown body about to be published
#     base-ref      what the branch is diffed against (default: origin/HEAD, then main)
#
#   --require-trust-package  adds trust-package (the trust package, ROADMAP.md Phase 62). This
#     is MODE SELECTION, not an override — it adds a check, never removes one.
#     /sparkle:close always passes it; a hand-written PR on this repo does not, which
#     keeps the rest of this gate universal. Same category as commit-guard's
#     --expect. There is otherwise NO override/skip flag: a gate the caller can
#     self-waive is not a gate. Same rule as scripts/commit-guard.sh.
#
#   --task <task-file>  adds deviations (the task file's deviations, from phase-approval-check.sh
#     --deviations, appear word for word under "## Where it deviated"). Mode selection too:
#     /sparkle:close passes it beside --require-trust-package; without it nothing changes.
#
# The body has three sections — Intent, Story, Verification — and nothing here
# checks their prose. What it checks is structural: are they present, is a
# breaking claim backed by a version bump, is there a dead session link. Those
# are facts, not opinions, so failing closed on them (the blocking checks) is safe. Everything
# else is a WARNING and never fails the gate: a check that blocks a
# teammate's hand-written body on formatting is a check that gets disabled.
#
# BLOCKING checks:
#   mandatory          Intent, Story, Verification are present and non-empty
#   no-session-link    no claude.ai/code/session_ URL (account-gated: dead for
#                      every reviewer but the author)
#   breaking-bump      a body claiming a breaking change carries a version bump
#                      in the diff
#   trust-package      (only with --require-trust-package) a non-empty
#                      "## Trust package" section carrying a non-empty
#                      "### Not covered" subsection
#   learned-review     a branch whose diff adds, changes or deletes a learned rule
#                      (.sparkle/agent-rules/_learned/) carries a line starting
#                      "REVIEW: learned rules". Read from the branch's diff, never
#                      from what the body or the model says happened. New rules
#                      count too: each one reaches every matching task once merged
#   reference-docs     .sparkle/profile.md, when the branch ADDS it, is named in the
#                      Verification section (read from the
#                      diff; what it was built from and the claims to check are prose)
#   deviations         (only with --task) "## Where it deviated" carries every line of
#                      `phase-approval-check.sh --deviations <task-file>` verbatim, and no
#                      other line claiming a phase count or a gate answer
#
# WARNING checks:
#   no-empty           no heading with nothing under it
#   unfilled           no template placeholder left in (<what>, TODO)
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
# (trust-package), it never removes one. /sparkle:close always passes it; a hand-written PR
# on this repo does not, which is what keeps the rest of this gate universal.
# Same category as commit-guard's --expect.
REQUIRE_TRUST_PACKAGE=0
TASK_FILE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --require-trust-package) REQUIRE_TRUST_PACKAGE=1; shift ;;
    --task)
      [ $# -ge 2 ] || die "--task needs a task file"
      TASK_FILE="$2"; shift 2 ;;
    --*) die "unknown flag '$1' — the flags are --require-trust-package and --task, and this gate has no override flags" ;;
    *) break ;;
  esac
done

BODY="${1:-}"
BASE="${2:-}"

case "$BODY" in
  -*) die "unknown flag '$BODY' — this gate has no override flags" ;;
  "") die "usage: pr-body-guard.sh [--require-trust-package] [--task <task-file>] <body-file> [base-ref]" ;;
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
# editor, but mandatory and section_of both compared the whole line for equality, so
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
# lines. mandatory, trust-package and no-empty judge whether a section has CONTENT, and a comment is not
# content -- but they only skipped a line that itself began with `<!--` or `-->`,
# so the inner lines of a multi-line comment counted as prose. The repo's own
# .github/pull_request_template.md puts a four-line comment under `## Intent`,
# and an untouched template therefore passed mandatory (bug hunt 2026-09-27, BUG-69).
# no-session-link and unfilled keep reading TEXT: a session link or a placeholder inside a comment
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

# --- mandatory: sections present and non-empty ----------------------------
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
  fail mandatory "mandatory section(s):$missing_or_empty"
else
  pass mandatory "Intent, Story, Verification all present and non-empty"
fi

# --- trust-package: the trust package (only with --require-trust-package) ----------------
# The trust package (ROADMAP.md Phase 62, context/pr-conventions.md § The trust package) is a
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
    fail trust-package "no '## Trust package' section (required by --require-trust-package)"
  elif [ -z "$tp_stripped" ]; then
    fail trust-package "'## Trust package' is empty apart from subheadings"
  else
    # "### Not covered", to the next "### " or "## ", inside the trust package
    # only: one under any other heading used to satisfy trust-package (bug hunt 2026-11-06,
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
      fail trust-package "'## Trust package' has no non-empty '### Not covered' subsection — a package that lists only green is an advert"
    else
      pass trust-package "trust package present with a non-empty '### Not covered'"
    fi
  fi
fi

# --- no-session-link: no account-gated session link ---------------------------------------
# Matches only an actual link (a scheme immediately before the host), not
# incidental prose that mentions the pattern — a changelog entry or a PR
# explaining why the link is banned must not itself trip this check. Same
# precedent as breaking-bump's bolded-callout narrowing below.
if [[ $TEXT == *"://claude.ai/code/session_"* ]]; then
  fail no-session-link "session URL present — account-gated, so it is a dead link for every reviewer but the author"
else
  pass no-session-link "no session link"
fi

# --- breaking-bump: a breaking claim carries a version bump ------------------------------
# Matches the bolded callout the PR body section specifies ("**Breaking**: ..."), and the other
# bold spellings of it ("**Breaking:** ...", "**Breaking change**: ..."), which
# used to pass with no bump (bug hunt 2026-11-06, BUG-110) -- not any
# incidental use of the word in prose — a Story beat describing risk/breaking
# status as "a pure function of the diff" must not itself trip this check.
# BUG-502: any bold span (`**` or `__`) whose text starts with the word, wherever
# it closes, so the "one bolded sentence" the PR body section asks for
# (`**Breaking: installs must re-run ignite.**`) and `__Breaking__:` count too.
# The word must touch the opening marker, as Markdown's own bold does: a closing
# `**` then a space then "breaking" (`**Risk:** breaking status ...`) is prose.
#
# Scoped to .claude-plugin/plugin.json specifically -- CLAUDE.md's "Updating
# the Plugin" section requires THAT file's own version field to move. Scanning
# every touched *.json for any added "version" substring let an unrelated
# bump (a package-lock.json dependency, a fixture) satisfy this check without
# the plugin's real version stamp ever moving (bug hunt 2026-09-26, BUG-56).
#
# --no-color --no-ext-diff: with a repo's `color.ui = always` every added line
# started with a colour code, so a real bump failed this gate (BUG-118).
BREAKING_RE='(\*\*|__)breaking([^[:alnum:]_]|__|$)'
if [[ $TEXT =~ $BREAKING_RE ]]; then
  if git diff --no-color --no-ext-diff "$BASE"...HEAD -- '.claude-plugin/plugin.json' 2>/dev/null | grep -qE '^\+.*"version"'; then
    pass breaking-bump "breaking change carries a version bump"
  else
    fail breaking-bump "body claims a breaking change but no \"version\" bump appears in .claude-plugin/plugin.json's diff"
  fi
fi

# --- learned-review: every learned-rule change carries the review line ---------------------
# Learned rules reach every later task's agents once their PR merges, so a reviewer reads each
# one: the rolling learning PR (context/learning.md) carries a `REVIEW: learned rules` line
# whenever its diff touches .sparkle/agent-rules/_learned/ at all. A new rule counts as much as a
# merged, retired or pruned one: it is new text every matching dispatch will carry. The facts
# come from the branch's diff against the base, never from what the body or the model says
# happened. Anything this cannot read stops the gate (exit 2).
#
# The line counts only in VISIBLE (a commented-out line is not in the body a
# reviewer reads) and only at the start of a line.
LEARNED_DIR='.sparkle/agent-rules/_learned/'

# The merge base is found first and the diff taken from it. "$BASE...HEAD" with no shared
# history is an error on some git versions and a whole-tree diff on others (the cloud's Linux
# git listed every rule as added, and learned-review passed), so it cannot be what refuses an unrelated base.
lr_base=$(git merge-base "$BASE" HEAD 2>/dev/null) \
  || die "learned-review cannot read the branch's diff of $LEARNED_DIR: no commit is shared with $BASE"
lr_list=$(git -c core.quotepath=off diff --no-color --no-ext-diff --no-renames --name-status \
  "$lr_base" HEAD -- "$LEARNED_DIR" 2>/dev/null) \
  || die "learned-review cannot read the branch's diff of $LEARNED_DIR against $BASE"
lr_changes=""
while IFS=$'\t' read -r lr_status lr_path; do
  [ -n "$lr_status" ] || continue
  case "$lr_status" in
    A) lr_changes+="${lr_path##*/} added; " ;;
    D) lr_changes+="${lr_path##*/} deleted; " ;;
    *) lr_changes+="${lr_path##*/} changed; " ;;
  esac
done <<< "$lr_list"
if [ -n "$lr_changes" ]; then
  lr_review=0
  while IFS= read -r line; do [[ $line == "REVIEW: learned rules"* ]] && { lr_review=1; break; }; done <<< "$VISIBLE"
  if [ "$lr_review" -eq 1 ]; then
    pass learned-review "learned rules changed (${lr_changes%; }); the body carries 'REVIEW: learned rules'"
  else
    fail learned-review "learned rules changed (${lr_changes%; }), but no line starts 'REVIEW: learned rules' (context/learning.md § The learning PR)"
  fi
fi

# --- reference-docs: an added agent-written reference document is named in Verification -----
# context/pr-conventions.md § Section rules: ignite's explorer agents write profile.md, and every
# later command treats it as fact. A PR that adds it must point the reviewer at it:
# Verification names the file (what it was built from, and the claims to check, are prose
# this cannot read).
# Read from the diff, not from the body. Only an ADDED file counts: a PR that edits one
# already on the base is not new agent output the reviewer has never seen.
refdoc_list=$(git -c core.quotepath=off diff --no-color --no-ext-diff --no-renames --name-only --diff-filter=A \
  "$lr_base" HEAD -- .sparkle/profile.md 2>/dev/null) \
  || die "reference-docs cannot read the branch's diff of the .sparkle reference documents against $BASE"
if [ -n "$refdoc_list" ]; then
  refdoc_ver=$(section_of Verification)
  refdoc_missing=""
  while IFS= read -r refdoc_path; do
    [ -n "$refdoc_path" ] || continue
    [[ $refdoc_ver == *"${refdoc_path##*/}"* ]] || refdoc_missing+=" ${refdoc_path##*/}"
  done <<< "$refdoc_list"
  if [ -n "$refdoc_missing" ]; then
    fail reference-docs "the branch adds agent-written reference document(s) that Verification does not name:$refdoc_missing (context/pr-conventions.md § Section rules)"
  else
    pass reference-docs "every added agent-written reference document is named in Verification"
  fi
fi

# --- deviations: "Where it deviated" carries the task file's own facts (only with --task) ----------------
# context/pr-conventions.md § Where it deviated. The facts are what phase-approval-check.sh --deviations prints
# from the task file: phases planned, phases built, each changes-requested gate answer. The body
# carries every one word for word, and no other line that claims a phase count or a gate answer, so
# a body that says three phases when the file says four fails. What the sentences around them say
# is prose, which this does not read. A task file that cannot be read stops the gate (exit 2).
if [ -n "$TASK_FILE" ]; then
  [ -f "$TASK_FILE" ] || die "task file not found: $TASK_FILE"
  deviations_facts=$(bash "$(dirname "${BASH_SOURCE[0]}")/phase-approval-check.sh" --deviations "$TASK_FILE" 2>&1) \
    || die "deviations cannot read the task file's deviations: $deviations_facts"
  if [[ $'\n'$VISIBLE$'\n' != *$'\n'"## Where it deviated"$'\n'* ]]; then
    fail deviations "no '## Where it deviated' section (required by --task)"
  else
    # Exact match for this check: the facts are case-sensitive text.
    shopt -u nocasematch
    deviations_have=$'\n'
    while IFS= read -r line; do
      while [[ $line == [[:space:]]* ]]; do line=${line#[[:space:]]}; done
      while [[ $line == *[[:space:]] ]]; do line=${line%[[:space:]]}; done
      deviations_have+="$line"$'\n'
    done <<< "$(section_of "Where it deviated")"
    deviations_missing=""; deviations_set=$'\n'
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      deviations_set+="$line"$'\n'
      [[ $deviations_have == *$'\n'"$line"$'\n'* ]] || deviations_missing+="${deviations_missing:+; }$line"
    done <<< "$deviations_facts"
    deviations_extra=""
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      claim=${line#- }
      case "$claim" in
        "phases planned:"*|"phases built:"*|"phase "[0-9]*" gate:"*)
          [[ $deviations_set == *$'\n'"$line"$'\n'* ]] || deviations_extra+="${deviations_extra:+; }$line" ;;
      esac
    done <<< "$deviations_have"
    shopt -s nocasematch
    if [ -n "$deviations_missing" ]; then
      fail deviations "'## Where it deviated' does not carry the task file's lines word for word (run phase-approval-check.sh --deviations): missing: $deviations_missing"
    elif [ -n "$deviations_extra" ]; then
      fail deviations "'## Where it deviated' has a phase or gate line the task file does not show: $deviations_extra"
    else
      pass deviations "'## Where it deviated' carries the task file's phase counts and gate answers"
    fi
  fi
fi

# --- no-empty: headings with nothing under them -------------------------------------
empty_heads=""; head_now=""; seen=0
while IFS= read -r line; do
  if [[ $line == "## "* ]]; then
    [ -n "$head_now" ] && [ "$seen" -eq 0 ] && empty_heads+="${head_now}; "
    head_now="${line:3}"; seen=0; continue
  fi
  [ -n "$line" ] && [ -n "$head_now" ] && seen=1
done <<< "$VISIBLE"
[ -n "$head_now" ] && [ "$seen" -eq 0 ] && empty_heads+="${head_now}; "
[ -n "$empty_heads" ] && warn no-empty "heading(s) with no content: ${empty_heads%; }"

# --- unfilled: template placeholders left unfilled -----------------------------------
# `shopt -s nocasematch` is set once at the top of this file for the checks that
# genuinely want it, and leaked here: the ordinary English word "todo" in prose
# matched the "TODO" placeholder and warned about an unfilled template
# (BUG-08, ROADMAP.md Phase 54). A placeholder is a literal token — match it
# case-sensitively, then restore the option for anything below.
shopt -u nocasematch
for ph in "<what>" "<link>" "<claim>" "<command>" "TODO"; do
  if [[ $TEXT == *"$ph"* ]]; then
    warn unfilled "unfilled template placeholder(s) remain — first: $ph"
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
