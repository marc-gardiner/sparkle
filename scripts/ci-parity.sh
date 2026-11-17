#!/usr/bin/env bash
# The commands a project's CI runs that /sparkle:build's verifier did not (ROADMAP.md Phase 87,
# Wave 3b, "Drift and parity"; docs/quality-programme-design.md § Drift and CI parity).
#
# The verifier finds its checks from profile.md § Commands and config files, and never reads
# .github/workflows/. So a phase can be green in the session and red on the pull request. This
# script reads every workflow file, pulls out each `run:` command, and prints the ones the verifier
# did not run. It is report-only: a command the verifier did not run is a fact for the human, never a
# failure.
#
# What counts as one command. GitHub runs each `run:` value as one shell script, and "When you
# provide multi-line commands, each line runs in the same shell"
# (https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax#jobsjob_idstepsrun).
# So a `|` block gives one command per line: blank lines and `#` comment lines are dropped, and a
# line ending in `\` is joined to the next. A single-line value, quoted or plain, is one command;
# so is a `>` block, its lines joined with spaces. A plain value loses a trailing ` # comment`, as
# YAML reads it. A `run:` whose value is a mapping (`defaults: run: shell: bash`) is not a command.
#
# Matching is exact after trimming and collapsing runs of spaces: `npm run test` in CI is not
# `npm test` in the verifier. A wrong "not run" line costs a glance; a fuzzy match that hid a real gap
# would cost a red pull request.
#
# Which files: every .yml and .yaml directly under the workflows directory (GitHub reads only
# those). The generated sparkle-quality-*.yml files ARE read: they are meant to run exactly
# the verifier's commands, so a line there that the verifier did not run means their commands went stale,
# which their own --check cannot see. Their sparkle-verdict job is skipped: it runs Sparkle's
# own verdict from a pinned Sparkle checkout (docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step), never a
# project check the verifier could run, so listing it would add the same lines to every phase.
# A `uses:` step (an action) is not a `run:` command and is not listed.
#
# Usage:
#   ci-parity.sh [--workflows <dir>] [--ran <command>]...
#       <dir> defaults to .github/workflows, from the current directory. Give --ran once per
#       command the verifier ran (setup, tests, build, lint); a multi-line command is one argument and
#       is split into lines the same way. No workflow directory, or no workflow file in it, is
#       not an error: the last line reads `ci: n/a`.
#
# Output: one `not run: <file>:<line>  <command>` line per command the verifier did not run, then the
# last line, `ci: <N> of <M> workflow command(s) not run by the verifier` (or `ci: n/a — <why>`).
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = the report printed (whatever it says), 2 = usage/error. Never 1.

set -uo pipefail

die() { printf 'ci-parity: %s\n' "$1" >&2; exit 2; }

# The parser. MODE=list prints `<file>:<line><TAB><command>` per command; MODE=ran prints the
# command alone. States: lit (a `|` block), fold (a `>` block), plain (a plain or quoted value
# running onto more lines), pending (an empty value: a mapping or a plain scalar follows), map
# (a mapping, skipped). A line indented no deeper than the `run:` key ends the value.
PARSE_AWK=$(cat <<'AWK'
function norm(s) { gsub(/[ \t]+/, " ", s); sub(/^ /, "", s); sub(/ $/, "", s); return s }
function emit(ln, s) {
  s = norm(s)
  if (s == "") return
  if (MODE == "ran") print s; else print fname ":" ln "\t" s
}
function finish() {
  if (st == "lit" && buf != "") emit(bufln, buf)
  if (st == "fold" || st == "plain") {
    if (qch != "" && substr(buf, length(buf)) == qch) buf = substr(buf, 1, length(buf) - 1)
    emit(bufln, buf)
  }
  st = ""; buf = ""; cont = 0; qch = ""; ci = -1
}
function content(line, ind, blank,   text) {
  if (st == "map") return
  if (blank) {
    if (st == "lit" && cont) { emit(bufln, buf); buf = ""; cont = 0 }
    return
  }
  if (ci < 0) ci = ind
  text = substr(line, (ind < ci ? ind : ci) + 1)
  if (st == "pending") {
    if (text ~ /^[A-Za-z0-9_-]+:([ \t]|$)/) { st = "map"; return }
    st = "plain"
  }
  if (st == "lit") {
    if (!cont) {
      if (text ~ /^[ \t]*#/) return
      buf = text; bufln = FNR
    } else buf = buf " " text
    if (substr(text, length(text)) == "\\") { buf = substr(buf, 1, length(buf) - 1); cont = 1 }
    else { emit(bufln, buf); buf = ""; cont = 0 }
    return
  }
  if (st == "plain") sub(/[ \t]+#.*$/, "", text)
  if (buf == "") { buf = text; bufln = FNR } else buf = buf " " text
}
BEGIN { ci = -1 }
FNR == 1 { finish(); fname = FILENAME; gen = (FILENAME ~ /(^|\/)sparkle-quality-[^\/]*$/); skipjob = 0 }
{
  sub(/\r$/, "")
  line = $0
  if (st != "") {
    blank = (line ~ /^[ \t]*$/)
    match(line, /^ */); ind = RLENGTH
    if (blank || ind > kc) { content(line, ind, blank); next }
    finish()
  }
  # A generated file's sparkle-verdict job is Sparkle's own step, not a project check (docs/quality-programme-design.md § Sparkle on the CI runner, and the verdict step).
  if (gen && line ~ /^  [A-Za-z0-9_-]+:[ \t]*$/) { k = line; gsub(/[ :\t]/, "", k); skipjob = (k == "sparkle-verdict") }
  if (skipjob) next
  if (!match(line, /^ *(- +)?run:([ \t]|$)/)) next
  pre = substr(line, 1, RLENGTH)
  kc = index(pre, "run:") - 1
  val = substr(line, RLENGTH + 1)
  sub(/^[ \t]+/, "", val); sub(/[ \t]+$/, "", val)
  bufln = FNR
  if (val ~ /^[|>][-+0-9]*([ \t]+#.*)?$/) { st = (substr(val, 1, 1) == "|") ? "lit" : "fold"; next }
  if (val == "" || val ~ /^#/) { st = "pending"; next }
  q = substr(val, 1, 1)
  if (q == "\"" || q == "'") {
    # A closed quote followed by a comment (`"npm test" # unit`): drop the comment, so the
    # value is read as one closed scalar, not one running onto the next lines (BUG-158).
    if ((q == "\"" && match(val, /^"([^"\\]|\\.)*"/)) || (q == "'" && match(val, /^'([^']|'')*'/)))
      if (substr(val, RLENGTH + 1) ~ /^[ \t]*#/) val = substr(val, 1, RLENGTH)
    if (length(val) > 1 && substr(val, length(val)) == q) {
      val = substr(val, 2, length(val) - 2)
      if (q == "'") gsub(/''/, "'", val); else gsub(/\\"/, "\"", val)
      emit(FNR, val)
      next
    }
    st = "plain"; qch = q; buf = substr(val, 2)
    next
  }
  sub(/[ \t]+#.*$/, "", val)
  st = "plain"; buf = val
}
END { finish() }
AWK
)

WF=".github/workflows"
RAN=()
while [ $# -gt 0 ]; do
  case "$1" in
    --workflows)
      [ $# -ge 2 ] && [ -n "$2" ] || die "--workflows takes a directory"
      WF="$2"; shift 2 ;;
    --ran)
      [ $# -ge 2 ] && [ -n "$2" ] || die "--ran takes a command (give it once per command the verifier ran)"
      RAN+=("$2"); shift 2 ;;
    -*) die "unknown flag '$1' — this script takes --workflows and --ran, and has no override flags" ;;
    *) die "unexpected argument '$1'" ;;
  esac
done

if [ ! -d "$WF" ]; then
  [ -e "$WF" ] && die "not a directory: $WF"
  printf 'ci: n/a — no %s directory\n' "$WF"
  exit 0
fi

FILES=()
for f in "$WF"/*.yml "$WF"/*.yaml; do
  [ -f "$f" ] || continue
  [ -r "$f" ] || die "cannot read $f"
  FILES+=("$f")
done
if [ "${#FILES[@]}" = 0 ]; then
  printf 'ci: n/a — no workflow file in %s\n' "$WF"
  exit 0
fi

# The commands the verifier ran, split into lines exactly as a `|` block is, one per line of $ran.
ran=$(mktemp) || die "cannot make a temp file"
trap 'rm -f "$ran"' EXIT
for c in ${RAN[@]+"${RAN[@]}"}; do
  { printf 'run: |\n'; printf '%s\n' "$c" | sed 's/^/  /'; } | awk -v MODE=ran "$PARSE_AWK"
done > "$ran" || die "could not read the --ran commands"

found=$(awk -v MODE=list "$PARSE_AWK" "${FILES[@]}") || die "could not read the workflow files"

total=0 missing=0
while IFS=$'\t' read -r where cmd; do
  [ -n "$where" ] || continue
  total=$((total + 1))
  grep -qxF -- "$cmd" "$ran" && continue
  missing=$((missing + 1))
  printf 'not run: %s  %s\n' "$where" "$cmd"
done <<< "$found"

if [ "$total" = 0 ]; then
  printf 'ci: n/a — no run: command in %s\n' "$WF"
  exit 0
fi
printf 'ci: %s of %s workflow command(s) not run by the verifier\n' "$missing" "$total"
exit 0
