#!/usr/bin/env bash
# The weekly mutation sweep: one suspect module of the project, mutation-tested with the tool
# for its ecosystem, and its score recorded as a trend (ROADMAP.md Phase 87 Wave 4, was Phase 25;
# docs/quality-programme-design.md § The weekly mutation sweep). It is a second checker of test-effectiveness, whose
# per-phase check is build's adversarial check. It is never a standing gate: its
# evidence line is always `advise`, so scripts/readings-record.sh never turns the weekly run red
# over a score, scripts/scheduled-issues.sh never opens an issue for one, and
# scripts/quality-profile.sh never reads it (test-effectiveness is per-phase; the profile reads
# the readings branch only for a nightly or weekly dimension). It prints, and with --report it
# writes the score report the weekly workflow uploads as a CI artifact. It commits nothing.
#
# The tools (Marc chose 2026-11-08), one per ecosystem, pinned below:
#   TS/JS (Node, Bun, Vue)  StrykerJS     https://stryker-mutator.io/docs/stryker-js/configuration/
#   .NET (C#)               Stryker.NET   https://stryker-mutator.io/docs/stryker-net/configuration/
#   Python                  mutmut        https://mutmut.readthedocs.io/en/latest/
# Any other ecosystem reads `not covered`. Bun and Vue go through StrykerJS like Node, and are
# not tested on a real project.
#
# The kept config: .sparkle/mutation.md, the only file the sweep keeps in the repo, and what turns
# the weekly sweep on (scripts/quality-ci.sh writes the weekly workflow when it exists and
# test-effectiveness is enforce or advise). Tool-neutral: the script translates it for each tool.
# Every line that is not blank and does not start with `#` must be
#   exclude: <glob> — <reason>          a file, or files, never mutated
#   exclude: <file>:<line> — <reason>   one line of a file, its mutants not counted
# with a reason that is not empty, or the reading is not covered. A glob is a bash pattern over
# the repo-relative path, in which `*` also matches `/`. An excluded file is never given to the
# tool. A line exclusion is applied to the tool's report: a mutant on that line counts as
# `excluded`, neither killed nor survived. mutmut reports a mutant's place within its function,
# not its file line, so a line exclusion in a Python file reads not covered (mutmut's own
# `# pragma: no mutate` is the way there). An empty file (comments only) excludes nothing.
#
# The suspect module, chosen from git alone (no model, no clock): a module is the directory a
# source file sits in, and only its own files (not its subdirectories). Source files are tracked
# files with a source extension (below), leaving out tests (a path part test, tests, __tests__,
# spec or specs; *.test.*, *.spec.*, test_*.py, *_test.*, *Tests.cs, *Test.cs) and the config's
# excluded files. From HEAD's history, the commits whose committer date (%cs) falls in the
# SWEEP_WINDOW days ending on --as-of: the module touched by the most `fix:` commits (a subject
# `fix:`, `fix(<scope>):` or either with `!`) wins; a tie goes to the most commits of any kind in
# the window, then to the path in byte order. With no fix commit in the window, the module with
# the most commits wins; with no commit at all, the reading is not covered. Its ecosystem is the
# one most of its source files have (a tie: TS/JS, then .NET, then Python, then the rest), and
# only those files are mutated.
#
# --module <dir> names the module instead (the bug hunt's aim step, `/sparkle:bug-hunt`, uses it
# on the modules it will read first). It replaces the window and the tally: no commit is read, so
# no source change in the window is needed and --as-of is optional (a date, when given, labels
# nothing but the report). It keeps everything else: the tool pins, the mode lookup, the module's
# own files and ecosystem, the line exclusions, the score and the two last lines. A missing
# .sparkle/mutation.md excludes nothing then (that file is the weekly sweep's switch, and the hunt
# runs in a repo that may have no .sparkle/); a present one is read as always, and a line in it
# that is not one of the two shapes is still not covered. <dir> is repo-relative: no leading `/`,
# no `..` part, a trailing `/` removed; `.` is the files of the root. One module per run.
#
# The score (https://stryker-mutator.io/docs/mutation-testing-elements/mutant-states-and-metrics/):
# detected (killed + timeout) / valid (detected + survived + no coverage), cut (never rounded) to two decimals.
# Compile and runtime errors, ignored and excluded mutants are not valid. The target is
# SWEEP_TARGET, Stryker's default `low` threshold (60%, https://stryker-mutator.io/docs/stryker-net/configuration/,
# `thresholds`); pass when the score is at or above it. Valid 0 is not covered.
#
# Not covered, never a pass (exit 2): no .sparkle/mutation.md (the weekly sweep; not with --module),
# or a line in it that is not one of the two shapes; no module changed in the window (the weekly
# sweep); no tool for the module's ecosystem; no
# package.json above a TS/JS module, no single .sln or .slnx for a .NET one, or a project that
# configures mutmut itself (pyproject.toml [tool.mutmut] or setup.cfg [mutmut], which mutmut
# would read instead); --install given and its file not ending in `install: ok` or
# `install: none — ...` (scripts/recorded-install.sh's result, docs/quality-programme-design.md § One recorded install); the tool's install
# failing (--install-tool); the tool missing; the run not finishing within --timeout; the tool
# writing no report, or one that cannot be read.
#
# Usage:
#   mutation-sweep.sh --as-of <YYYY-MM-DD> [--quality <quality.md>] [--timeout <seconds>]
#                     [--install <file>] [--install-tool] [--report <dir>] <repo>
#   mutation-sweep.sh --module <dir> [--quality <quality.md>] [--timeout <seconds>]
#                     [--install <file>] [--install-tool] [--report <dir>] <repo>
#     --as-of        the run's UTC date; the window ends on it. Passed in, never read from a
#                    clock (the weekly workflow passes `date -u +%Y-%m-%d`). Optional with --module
#     --module       the module to mutate, a repo-relative folder, instead of the one the window
#                    picks (above). The first output line is then
#                      sweep: module <dir> (named with --module)
#     --quality      the project's quality.md (left out: the topology check's own default)
#     --timeout      the cap on the tool's run, SWEEP_TIMEOUT (4 hours) by default, which leaves
#                    room inside the 6 hours a GitHub-hosted job may run
#                    (https://docs.github.com/en/actions/reference/limits) for the installs.
#                    It changes no verdict, only when a run is not covered
#     --install      scripts/recorded-install.sh's output, as flake-scan.sh reads it
#     --install-tool install the pinned tool first (the weekly workflow; a fresh runner). Without
#                    it the tool must already be installed: `npx stryker`, `dotnet stryker` or
#                    `mutmut`
#     --report       write <dir>/mutation-sweep.md (the score report) and, when the tool wrote
#                    one, its JSON report beside it. Never in the repo: the workflow uploads it
#   Prints, in this order:
#     sweep: module <dir> (<f> fix: commit(s), <c> commit(s) in the <n> days to <as-of>)
#       or, with --module: sweep: module <dir> (named with --module)
#     sweep: <tool> over <k> file(s) of <dir>
#     survivor: <file>:<line> <mutator> — <what the suite missed>   one per survivor, first 20
#       | - <the original line>
#       | + <the line as mutated>                                  (Stryker; mutmut: its diff)
#     survivor: ... and <m> more in the report                    when there are more
#     sweep: <file> killed=<k> survived=<s> ... score <x>          one per file
#     sweep: not covered — <why>                                   instead, when it is
#   then the counts line and the evidence line (docs/quality-programme-design.md § Evidence lines), last:
#     test-effectiveness counts: killed=<n> survived=<n> timeout=<n> no-coverage=<n> errors=<n> ignored=<n> excluded=<n> score-pct=<n>
#     test-effectiveness | advise | scripts/mutation-sweep.sh | <score> (<module>) | 0.6 | <result>
#   The counts ride the readings line's counts field (scripts/lib/readings.sh), and the module
#   rides its measured field, so readings/test-effectiveness.tsv on sparkle-readings is the trend
#   per run, and the same file read for one module is its trend. Off reads
#   `not covered — off ...` and n/a `skipped — <reason>`, with that mode, and nothing runs.
#   Exit 0 when the reading passes (or it is off or n/a), 1 when it fails, 2 when it is not
#   covered, or on a usage error.
#
# The generated mutant set is never kept: StrykerJS's sandbox and Stryker.NET's output go to a
# temporary folder or the tool's own, mutmut's mutants/ stays in the checkout the run throws
# away, and --report holds only the score report and the tool's JSON. A mutmut run by hand
# leaves mutants/ in the repo; the script says so.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.

set -uo pipefail
export LC_ALL=C

ID=test-effectiveness
CHK=scripts/mutation-sweep.sh
SWEEP_CONFIG=.sparkle/mutation.md
SWEEP_WINDOW=28
SWEEP_TIMEOUT=14400
SWEEP_INSTALL_TIMEOUT=1800
SWEEP_TARGET=0.6
SWEEP_SHOWN=20

# The tools, pinned for the weekly workflow (--install-tool). Read 2026-11-08:
#   @stryker-mutator/core  https://registry.npmjs.org/@stryker-mutator/core (latest 10.1.1)
#   dotnet-stryker         https://api.nuget.org/v3-flatcontainer/dotnet-stryker/index.json (5.0.0)
#   mutmut                 https://pypi.org/pypi/mutmut/json (3.8.1, 2026-10-28)
STRYKER_JS_PKG="@stryker-mutator/core@10.1.1"
STRYKER_NET_VERSION="5.0.0"
MUTMUT_REQ="mutmut==3.8.1"

die() { printf 'mutation-sweep: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOPO="$SCRIPT_DIR/quality-topology-check.sh"
# shellcheck source=lib/readings.sh
. "$SCRIPT_DIR/lib/readings.sh"

USAGE="usage: mutation-sweep.sh --as-of <YYYY-MM-DD> | --module <dir> [--quality <quality.md>] [--timeout <seconds>] [--install <file>] [--install-tool] [--report <dir>] <repo>"
ASOF="" MODARG="" QUALITY="" ROOT="" TIMEOUT="$SWEEP_TIMEOUT" INSTALL="" TOOLS=0 REPORT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --as-of) [ $# -ge 2 ] && [ -n "$2" ] || die "--as-of takes a date"; ASOF="$2"; shift 2 ;;
    --module) [ $# -ge 2 ] && [ -n "$2" ] || die "--module takes a folder"; MODARG="$2"; shift 2 ;;
    --quality) [ $# -ge 2 ] && [ -n "$2" ] || die "--quality takes a file"; QUALITY="$2"; shift 2 ;;
    --timeout)
      [ $# -ge 2 ] && [[ "$2" =~ ^[1-9][0-9]*$ ]] || die "--timeout takes a whole number of seconds above 0"
      TIMEOUT="$2"; shift 2 ;;
    --install) [ $# -ge 2 ] && [ -n "$2" ] || die "--install takes a file"; INSTALL="$2"; shift 2 ;;
    --install-tool) TOOLS=1; shift ;;
    --report) [ $# -ge 2 ] && [ -n "$2" ] || die "--report takes a directory"; REPORT="$2"; shift 2 ;;
    -*) die "unknown flag '$1' — the flags are --as-of, --module, --quality, --timeout, --install, --install-tool and --report; there is no override" ;;
    *) [ -z "$ROOT" ] || die "one repo only — $USAGE"; ROOT="$1"; shift ;;
  esac
done
[ -n "$ROOT" ] && { [ -n "$ASOF" ] || [ -n "$MODARG" ]; } || die "$USAGE"
[ -z "$ASOF" ] || readings_date_ok "$ASOF" || die "--as-of '$ASOF' is not a real date written YYYY-MM-DD"
if [ -n "$MODARG" ]; then
  while [ "${#MODARG}" -gt 1 ] && [ "${MODARG%/}" != "$MODARG" ]; do MODARG="${MODARG%/}"; done
  case "$MODARG" in /*|[A-Za-z]:*) die "--module '$MODARG' is not a repo-relative folder: no leading '/' and no drive letter" ;; esac
  case "/$MODARG/" in */../*) die "--module '$MODARG' holds a '..' part: the folder must lie inside the repo" ;; esac
fi
[ -d "$ROOT" ] || die "not a directory: $ROOT"
[ -z "$QUALITY" ] || [ -f "$QUALITY" ] || die "quality.md not found: $QUALITY"
ROOT=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || die "not a git repository: $ROOT"
if [ -n "$REPORT" ]; then
  mkdir -p "$REPORT" 2>/dev/null || die "cannot make the report directory: $REPORT"
  REPORT=$(cd "$REPORT" && pwd)
fi

eff=$(bash "$TOPO" --effective ${QUALITY:+"$QUALITY"} 2>&1 < /dev/null); rc=$?
[ "$rc" -eq 0 ] || die "the project's quality.md fails scripts/quality-topology-check.sh (exit $rc) — run it for the reasons"
row=$(printf '%s\n' "$eff" | tr -d '\r' | awk -F'\t' -v id="$ID" '$1 == id')
[ -n "$row" ] || die "$ID is not in the registry's effective topology"
IFS=$'\t' read -r _ MODE src _ <<< "$row"

MODULE="-" REPORT_MD=""
# evidence <measured> <result> <exit> -- the last line, then exit.
evidence() {
  printf '%s | %s | %s | %s | %s | %s\n' "$ID" "$MODE" "$CHK" "$1" "$THR" "$2"
  exit "$3"
}
# report_line <text> -- a line of the score report, when --report was given.
report_line() { [ -z "$REPORT_MD" ] || printf '%s\n' "$1" >> "$REPORT_MD"; }
uncovered() {
  printf 'sweep: not covered — %s\n' "$1"
  report_line "" ; report_line "**Not covered:** $1"
  evidence "-" "not covered — $1" 2
}

THR="$SWEEP_TARGET"
case "$MODE" in
  off)
    if [ "$src" = named ]; then why="off in quality.md"; else why="off by default"; fi
    THR=-; evidence - "not covered — $why" 0 ;;
  "n/a"*) why="${MODE#n/a — }"; MODE=n/a THR=-; evidence - "skipped — $why" 0 ;;
esac
# The sweep reports; it never gates (the header).
MODE=advise

if [ -n "$REPORT" ]; then
  REPORT_MD="$REPORT/mutation-sweep.md"
  printf '# Mutation sweep, %s\n\nWritten by Sparkle'"'"'s %s. A CI artifact: never commit it.\n' "${ASOF:-module $MODARG}" "$CHK" > "$REPORT_MD"
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/mutation-sweep.XXXXXX") || die "cannot make a temp folder"
RESTORE=""
cleanup() {
  if [ -n "$RESTORE" ]; then
    if [ -f "$WORK/setup.cfg.keep" ]; then cp "$WORK/setup.cfg.keep" "$RESTORE"; else rm -f "$RESTORE"; fi
  fi
  rm -rf "$WORK"
}
trap cleanup EXIT

# --- the kept config ----------------------------------------------------------------------
CFG="$ROOT/$SWEEP_CONFIG"
CFG_IN="$CFG"
if [ ! -f "$CFG" ]; then
  [ -n "$MODARG" ] || uncovered "no $SWEEP_CONFIG: the sweep's config, with one reason per excluded file or line, is what the sweep reads (comments alone exclude nothing)"
  CFG_IN=/dev/null   # --module with no config: nothing is excluded
fi
EX_GLOBS=() EX_LINES=() n=0
while IFS= read -r l || [ -n "$l" ]; do
  n=$((n + 1)); l="${l%$'\r'}"
  [[ "$l" =~ ^[[:space:]]*(#|$) ]] && continue
  if [[ "$l" =~ ^exclude:\ +(.+)\ —\ +(.*[^[:space:]].*)$ ]] && [[ "${BASH_REMATCH[1]}" != *" — "* ]]; then
    p="${BASH_REMATCH[1]}"; p="${p%"${p##*[![:space:]]}"}"
    if [[ "$p" =~ ^(.+):([1-9][0-9]*)$ ]]; then EX_LINES+=("${BASH_REMATCH[1]}:${BASH_REMATCH[2]}")
    else EX_GLOBS+=("$p"); fi
    continue
  fi
  uncovered "line $n of $SWEEP_CONFIG is not \`exclude: <glob> — <reason>\` or \`exclude: <file>:<line> — <reason>\`, with a reason"
done < "$CFG_IN"

# excluded <path> -- 0 when the config excludes the whole file.
excluded() {
  local g
  for g in "${EX_GLOBS[@]+"${EX_GLOBS[@]}"}"; do
    # shellcheck disable=SC2053  # the glob is a pattern on purpose
    [[ "$1" == $g ]] && return 0
  done
  return 1
}

# eco_of <path> -- js, dotnet, python, other (a source file with no tool), or nothing.
eco_of() {
  case "$1" in
    *.ts|*.tsx|*.mts|*.cts|*.js|*.jsx|*.mjs|*.cjs|*.vue) printf 'js' ;;
    *.cs) printf 'dotnet' ;;
    *.py) printf 'python' ;;
    *.go|*.rs|*.java|*.kt|*.rb|*.php|*.swift|*.scala|*.c|*.cc|*.cpp|*.h|*.hpp|*.fs|*.vb|*.dart|*.ex|*.exs) printf 'other' ;;
  esac
}

# is_source <path> -- a source file the sweep may choose: a source extension, not a test, not
# excluded.
is_source() {
  local b="${1##*/}"
  [ -n "$(eco_of "$1")" ] || return 1
  case "/$1" in */test/*|*/tests/*|*/__tests__/*|*/spec/*|*/specs/*) return 1 ;; esac
  case "$b" in *.test.*|*.spec.*|test_*.py|*_test.*|*Tests.cs|*Test.cs) return 1 ;; esac
  excluded "$1" && return 1
  return 0
}

modof() { case "$1" in */*) printf '%s' "${1%/*}" ;; *) printf '.' ;; esac; }

# --- the suspect module ---------------------------------------------------------------------
if [ -n "$MODARG" ]; then
  MODULE="$MODARG"
  printf 'sweep: module %s (named with --module)\n' "$MODULE"
  report_line ""; report_line "Module: \`$MODULE\`, named with --module."
else
  END=$(readings_days "$ASOF"); START=$((END - SWEEP_WINDOW + 1))
  declare -A FIX=() ALL=()
  in_win=0 is_fix=0
  declare -A SEEN=()
  while IFS= read -r l; do
    l="${l%$'\r'}"
    if [[ "$l" == $'\x01'* ]]; then
      d="${l:1:10}" s="${l:12}"
      in_win=0 is_fix=0 SEEN=()
      if readings_date_ok "$d"; then
        dn=$(readings_days "$d")
        [ "$dn" -ge "$START" ] && [ "$dn" -le "$END" ] && in_win=1
      fi
      [[ "$s" =~ ^fix(\([^\)]*\))?!?: ]] && is_fix=1
      continue
    fi
    [ "$in_win" = 1 ] && [ -n "$l" ] || continue
    is_source "$l" || continue
    m=$(modof "$l")
    [ -z "${SEEN[$m]+x}" ] || continue
    SEEN[$m]=1
    ALL[$m]=$(( ${ALL[$m]:-0} + 1 ))
    [ "$is_fix" = 0 ] || FIX[$m]=$(( ${FIX[$m]:-0} + 1 ))
  done < <(git -C "$ROOT" -c core.quotepath=off log --no-merges --format=$'\x01%cs %s' --name-only HEAD 2>/dev/null)

  [ "${#ALL[@]}" -gt 0 ] || uncovered "no source file changed in the $SWEEP_WINDOW days to $ASOF, so no module is suspect"
  MODULE=$(for m in "${!ALL[@]}"; do printf '%s\t%s\t%s\n' "${FIX[$m]:-0}" "${ALL[$m]}" "$m"; done \
    | sort -t$'\t' -k1,1nr -k2,2nr -k3,3 | head -1 | cut -f3)
  printf 'sweep: module %s (%s fix: commit(s), %s commit(s) in the %s days to %s)\n' \
    "$MODULE" "${FIX[$MODULE]:-0}" "${ALL[$MODULE]}" "$SWEEP_WINDOW" "$ASOF"
  report_line ""; report_line "Module: \`$MODULE\`, chosen with ${FIX[$MODULE]:-0} \`fix:\` commit(s) and ${ALL[$MODULE]} commit(s) in the $SWEEP_WINDOW days to $ASOF."
fi
[[ "$MODULE" != *"|"* ]] || uncovered "the module's path '$MODULE' holds a '|', which the evidence line cannot carry"

# The module's own source files, tracked at HEAD, and its ecosystem.
FILES=()
declare -A ECN=()
while IFS= read -r f; do
  f="${f%$'\r'}"
  [ "$(modof "$f")" = "$MODULE" ] && is_source "$f" || continue
  e=$(eco_of "$f"); ECN[$e]=$(( ${ECN[$e]:-0} + 1 ))
  FILES+=("$f")
done < <(git -C "$ROOT" -c core.quotepath=off ls-files -- "$([ "$MODULE" = . ] && printf ':/' || printf '%s/' "$MODULE")" 2>/dev/null)
ECO="" best=-1
for e in js dotnet python other; do
  [ "${ECN[$e]:-0}" -gt "$best" ] || continue
  best=${ECN[$e]:-0}; ECO=$e
done
[ "$best" -gt 0 ] || uncovered "the module $MODULE has no tracked source file at HEAD any more"
MFILES=()
for f in "${FILES[@]}"; do [ "$(eco_of "$f")" = "$ECO" ] && MFILES+=("$f"); done
case "$ECO" in
  js) TOOL=StrykerJS ;; dotnet) TOOL=Stryker.NET ;; python) TOOL=mutmut ;;
  *) uncovered "no mutation tool for the files of $MODULE (${MFILES[0]##*.}): the sweep runs StrykerJS for TS/JS, Stryker.NET for C# and mutmut for Python" ;;
esac
if [ "$ECO" = python ] && [ "${#EX_LINES[@]}" -gt 0 ]; then
  for x in "${EX_LINES[@]}"; do
    for f in "${MFILES[@]}"; do
      [ "${x%:*}" != "$f" ] || uncovered "$SWEEP_CONFIG excludes line ${x##*:} of $f, and mutmut reports a mutant's place in its function, not its file line — write mutmut's \`# pragma: no mutate\` on that line instead"
    done
  done
fi
printf 'sweep: %s over %d file(s) of %s\n' "$TOOL" "${#MFILES[@]}" "$MODULE"
report_line "Tool: $TOOL, over ${#MFILES[@]} file(s)."

# --- the install (docs/quality-programme-design.md § One recorded install) ---------------------------------------------------------------------
if [ -n "$INSTALL" ]; then
  il=$(tr -d '\r' < "$INSTALL" 2>/dev/null | grep -av '^[[:space:]]*$' | tail -n 1)
  case "$il" in
    "install: ok"|"install: none — "*) ;;
    "install: failed — "*) uncovered "the recorded Install command did not succeed (${il#install: failed — }), so the tests were not run" ;;
    *) uncovered "no install result in $INSTALL (scripts/recorded-install.sh's last line), so the tests were not run" ;;
  esac
fi

# run_capped <seconds> <dir> <command>... -- runs the command in <dir> with no input, its output
# in $WORK/run.out; sets RC, and TIMED=1 when it was stopped at the cap. The command and the
# watchdog each get a process group of their own (set -m), as flake-scan.sh's runs.
run_capped() {
  local cap="$1" dir="$2" pid wd flag="$WORK/timed-out"
  shift 2
  rm -f "$flag"; TIMED=0
  set -m
  (cd "$dir" && exec "$@") > "$WORK/run.out" 2>&1 < /dev/null &
  pid=$!
  ( sleep "$cap"; : > "$flag"; kill -TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null
    sleep 2; kill -KILL -- "-$pid" 2>/dev/null ) > /dev/null 2>&1 &
  wd=$!
  set +m
  wait "$pid"; RC=$?
  kill -TERM -- "-$wd" 2>/dev/null || kill -TERM "$wd" 2>/dev/null
  wait "$wd" 2>/dev/null
  [ ! -e "$flag" ] || TIMED=1
}
last_out() { tr -d '\r' < "$WORK/run.out" | grep -av '^[[:space:]]*$' | tail -n 1; }

# install_tool <dir> <command>... -- the pinned tool's install, when --install-tool was given.
install_tool() {
  [ "$TOOLS" = 1 ] || return 0
  run_capped "$SWEEP_INSTALL_TIMEOUT" "$@"
  [ "$TIMED" = 0 ] || uncovered "the $TOOL install did not finish within ${SWEEP_INSTALL_TIMEOUT}s"
  [ "$RC" -eq 0 ] || uncovered "the $TOOL install failed (exit $RC: $(last_out))"
}

# run_tool <dir> <command>... -- the tool's run, capped at --timeout.
run_tool() {
  command -v "$2" > /dev/null 2>&1 || uncovered "$2 is not installed, so $TOOL cannot run (the weekly workflow passes --install-tool)"
  run_capped "$TIMEOUT" "$@"
  [ "$TIMED" = 0 ] || uncovered "the $TOOL run did not finish within ${TIMEOUT}s and was stopped"
}

# A row per mutant, tab-separated, into $WORK/mutants.tsv:
#   <repo-relative file> <line or -> <state> <mutator> <what the suite missed> <original> <mutated>
# state: killed timeout survived no-coverage errors ignored. Lines with tabs or newlines in them
# are flattened to spaces.
ROWS="$WORK/mutants.tsv"; : > "$ROWS"

# stryker_rows <report.json> <dir prefix> -- the rows of a mutation-testing-report-schema report
# (https://github.com/stryker-mutator/mutation-testing-elements/tree/master/packages/report-schema):
# files keyed by path, each with its source and mutants (status, location.start/end line and
# column, from 1, end exclusive; replacement; coveredBy).
stryker_rows() {
  jq -r --arg pre "$2" '
    def flat: gsub("[\t\r\n]"; " ");
    .files | to_entries[] | .key as $k | (.value.source | split("\n")) as $src | .value.mutants[] |
    ( .status ) as $s |
    ( {Killed:"killed", Timeout:"timeout", Survived:"survived", NoCoverage:"no-coverage",
       CompileError:"errors", RuntimeError:"errors", Ignored:"ignored", Pending:"ignored"}[$s] // "errors" ) as $st |
    .location.start.line as $l | .location.end.line as $el |
    ($src[$l - 1] // "") as $orig |
    ( if $el == $l then ($orig[0:(.location.start.column - 1)] + (.replacement // "") + $orig[(.location.end.column - 1):])
      else ((.replacement // "") | split("\n")[0]) end ) as $mut |
    ( if $st == "no-coverage" then "no test runs this line"
      elif (.coveredBy | length) > 0 then "\(.coveredBy | length) test(s) ran it and passed"
      else "the suite passed with this change" end ) as $miss |
    [ (if ($k | test("^(/|[A-Za-z]:)")) then $k else $pre + $k end), ($l | tostring), $st,
      (.mutatorName | flat), $miss, ($orig | flat), ($mut | flat) ] | @tsv' "$1"
}

# glob_escape <path> -- <path> with a backslash before each character a glob reads as syntax.
glob_escape() {
  local s="$1" out="" c i
  for ((i = 0; i < ${#s}; i++)); do
    c="${s:i:1}"
    case "$c" in
      '\'|'['|']'|'('|')'|'{'|'}'|'*'|'?'|'!') out+="\\$c" ;;
      *) out+="$c" ;;
    esac
  done
  printf '%s' "$out"
}

# rel_to <dir> -- <dir> relative to the repo root, with a trailing slash ("" for the root).
rel_to() { local r="${1#"$ROOT"}"; r="${r#/}"; [ -z "$r" ] || r="$r/"; printf '%s' "$r"; }

case "$ECO" in
  js)
    # The nearest package.json at or above the module.
    d="$ROOT/$MODULE"; [ "$MODULE" != . ] || d="$ROOT"
    while [ ! -f "$d/package.json" ] && [ "$d" != "$ROOT" ]; do d="${d%/*}"; done
    [ -f "$d/package.json" ] || uncovered "no package.json at or above $MODULE, so StrykerJS has no project to run in"
    pre=$(rel_to "$d")
    # CR-6: StrykerJS reads `mutate` as glob patterns
    # (https://stryker-mutator.io/docs/stryker-js/configuration/), so a path such as
    # app/[id]/page.tsx would match no file. Each glob character gets a backslash.
    rels=(); for f in "${MFILES[@]}"; do rels+=("$(glob_escape "${f#"$pre"}")"); done
    # testRunner `command` (StrykerJS's default) runs `npm test` and reads its exit code.
    jq -n --arg out "$WORK/mutation.json" '{mutate: $ARGS.positional, testRunner: "command",
      reporters: ["json", "clear-text"], jsonReporter: {fileName: $out}}' --args "${rels[@]}" > "$WORK/stryker.sweep.conf.json" \
      || uncovered "jq could not write StrykerJS's config"
    install_tool "$d" npm install --no-save "$STRYKER_JS_PKG"
    run_tool "$d" npx stryker run "$WORK/stryker.sweep.conf.json"
    [ -s "$WORK/mutation.json" ] || uncovered "StrykerJS wrote no report (exit $RC: $(last_out))"
    cp "$WORK/mutation.json" "$WORK/tool-report.json"
    stryker_rows "$WORK/mutation.json" "$pre" > "$ROWS" 2>/dev/null || uncovered "StrykerJS's report could not be read as a mutation-testing report"
    ;;
  dotnet)
    mapfile -t slns < <(git -C "$ROOT" -c core.quotepath=off ls-files -- '*.sln' '*.slnx' 2>/dev/null | tr -d '\r')
    [ "${#slns[@]}" -eq 1 ] || uncovered "Stryker.NET is run on a solution, and the repo tracks ${#slns[@]} .sln or .slnx files, not one"
    sln="${slns[0]}"; sd="$ROOT"; case "$sln" in */*) sd="$ROOT/${sln%/*}" ;; esac
    margs=()
    for f in "${MFILES[@]}"; do
      # Each file relative to the folder of the nearest .csproj above it.
      p="$ROOT/${f%/*}"; [[ "$f" == */* ]] || p="$ROOT"
      while ! compgen -G "$p/*.csproj" > /dev/null && [ "$p" != "$ROOT" ]; do p="${p%/*}"; done
      margs+=(-m "${f#"$(rel_to "$p")"}")
    done
    install_tool "$sd" dotnet tool install dotnet-stryker --version "$STRYKER_NET_VERSION" --create-manifest-if-needed
    run_tool "$sd" dotnet stryker --solution "${sln##*/}" "${margs[@]}" -r json -O "$WORK/stryker-net"
    rep=$(find "$WORK/stryker-net" -name 'mutation-report.json' -type f 2>/dev/null | head -1)
    [ -n "$rep" ] || uncovered "Stryker.NET wrote no mutation-report.json (exit $RC: $(last_out))"
    cp "$rep" "$WORK/tool-report.json"
    stryker_rows "$rep" "$(rel_to "$sd")" > "$ROWS" 2>/dev/null || uncovered "Stryker.NET's report could not be read as a mutation-testing report"
    # A key that is a full path is made repo-relative.
    awk -F'\t' -v OFS='\t' -v root="$ROOT/" 'index($1, root) == 1 { $1 = substr($1, length(root) + 1) } 1' "$ROWS" > "$WORK/rows2" && mv "$WORK/rows2" "$ROWS"
    ;;
  python)
    if [ -f "$ROOT/pyproject.toml" ] && grep -aq '^\[tool\.mutmut\]' "$ROOT/pyproject.toml"; then
      uncovered "pyproject.toml has its own [tool.mutmut] section, which mutmut reads before anything the sweep writes — move its exclusions to $SWEEP_CONFIG"
    fi
    if [ -f "$ROOT/setup.cfg" ] && grep -aq '^\[mutmut\]' "$ROOT/setup.cfg"; then
      uncovered "setup.cfg has its own [mutmut] section — move its exclusions to $SWEEP_CONFIG"
    fi
    # mutmut reads setup.cfg's [mutmut] when pyproject.toml has no [tool.mutmut]; only_mutate
    # takes paths ending in .py. The file is put back when the script ends.
    [ ! -f "$ROOT/setup.cfg" ] || cp "$ROOT/setup.cfg" "$WORK/setup.cfg.keep"
    RESTORE="$ROOT/setup.cfg"
    { printf '\n[mutmut]\nonly_mutate=\n'; for f in "${MFILES[@]}"; do printf '    %s\n' "$f"; done; } >> "$ROOT/setup.cfg"
    install_tool "$ROOT" python3 -m pip install "$MUTMUT_REQ"
    run_tool "$ROOT" mutmut run
    printf "sweep: mutmut's generated mutant set is in mutants/ — never commit it\n"
    for f in "${MFILES[@]}"; do
      meta="$ROOT/mutants/$f.meta"
      [ -f "$meta" ] || continue
      # status_by_exit_code, mutmut 3.8.1 src/mutmut/stats.py: 1 and 3 killed, 0 survived,
      # 5 and 33 no tests, 34 skipped, 36, 24, -24, 152 and 255 timeout, 37 caught by type
      # check, null not checked, 2 interrupted; anything else suspicious or segfault.
      jq -r --arg f "$f" '.exit_code_by_key | to_entries[] |
        ( .value as $c |
          if $c == 1 or $c == 3 or $c == 37 then "killed"
          elif $c == 0 then "survived"
          elif $c == 5 or $c == 33 then "no-coverage"
          elif $c == 36 or $c == 24 or $c == -24 or $c == 152 or $c == 255 then "timeout"
          elif $c == null or $c == 2 or $c == 34 then "ignored"
          else "errors" end ) as $st |
        [ $f, "-", $st, .key,
          (if $st == "no-coverage" then "no test runs this function" else "the tests mutmut ran for it passed with this change" end),
          "", "" ] | @tsv' "$meta" >> "$ROWS" 2>/dev/null || uncovered "mutmut's results for $f could not be read ($meta)"
    done
    [ -s "$ROWS" ] || uncovered "mutmut wrote no results for $MODULE (exit $RC: $(last_out))"
    ;;
esac

# Line exclusions, applied to the report: a mutant on an excluded line is `excluded`.
if [ "${#EX_LINES[@]}" -gt 0 ]; then
  printf '%s\n' "${EX_LINES[@]}" > "$WORK/exlines"
  awk -F'\t' -v OFS='\t' 'NR == FNR { ex[$0] = 1; next } ($1 ":" $2) in ex { $3 = "excluded" } 1' "$WORK/exlines" "$ROWS" > "$WORK/rows2" \
    && mv "$WORK/rows2" "$ROWS"
fi

# --- survivors, per file, the score -----------------------------------------------------------
[ -z "$REPORT_MD" ] || { printf '\n## Survivors\n\n'; } >> "$REPORT_MD"
shown=0 total=0
while IFS=$'\t' read -r f l st mu miss orig mut; do
  case "$st" in survived|no-coverage) ;; *) continue ;; esac
  total=$((total + 1))
  ref="$f:$l"; [ "$l" != - ] || ref="$f ($mu)"
  diffs=()
  if [ "$ECO" = python ]; then
    # mutmut show prints `# <name>: <status>`, then a unified diff of the mutant's function.
    while IFS= read -r dl; do diffs+=("${dl%$'\r'}"); done < <(cd "$ROOT" && mutmut show "$mu" 2>/dev/null | grep -a '^[-+][^-+]' | head -4)
    hl=$(cd "$ROOT" && mutmut show "$mu" 2>/dev/null | sed -n 's/^@@ -\([0-9]*\).*/\1/p' | head -1)
    [ -z "$hl" ] || ref="$f ($mu, line $hl of its function)"
    line="survivor: $ref — $miss"
  else
    diffs=("- $orig" "+ $mut")
    line="survivor: $ref $mu — $miss"
  fi
  if [ "$shown" -lt "$SWEEP_SHOWN" ]; then
    printf '%s\n' "$line"; for dl in "${diffs[@]+"${diffs[@]}"}"; do printf '  | %s\n' "$dl"; done
    shown=$((shown + 1))
  fi
  if [ -n "$REPORT_MD" ]; then
    { printf -- '- %s\n' "${line#survivor: }"
      [ "${#diffs[@]}" -eq 0 ] || { printf '\n  ```diff\n'; for dl in "${diffs[@]}"; do printf '  %s\n' "$dl"; done; printf '  ```\n'; }
    } >> "$REPORT_MD"
  fi
done < "$ROWS"
[ "$total" -le "$shown" ] || printf 'survivor: ... and %d more in the report\n' "$((total - shown))"
[ "$total" -gt 0 ] || report_line "None."

# tally -- per file, then the whole: killed survived timeout no-coverage errors ignored excluded.
tally() {
  awk -F'\t' '
    { f[$1] = 1; c[$1, $3]++; t[$3]++ }
    function line(name, k, s, tm, nc, e, ig, x,   v, sc) {
      v = k + tm + s + nc
      sc = (v > 0) ? sprintf("%.2f", int(100 * (k + tm) / v) / 100) : "-"
      printf "%s\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%s\n", name, k, s, tm, nc, e, ig, x, sc
    }
    END {
      n = 0; for (k in f) names[++n] = k
      for (i = 2; i <= n; i++) { v = names[i]; for (j = i - 1; j >= 1 && names[j] > v; j--) names[j + 1] = names[j]; names[j + 1] = v }
      for (i = 1; i <= n; i++) { k = names[i]; line(k, c[k,"killed"], c[k,"survived"], c[k,"timeout"], c[k,"no-coverage"], c[k,"errors"], c[k,"ignored"], c[k,"excluded"]) }
      line("ALL", t["killed"], t["survived"], t["timeout"], t["no-coverage"], t["errors"], t["ignored"], t["excluded"])
    }' "$ROWS"
}
[ -z "$REPORT_MD" ] || printf '\n## Score per file\n\n| File | Killed | Survived | Timeout | No coverage | Errors | Ignored | Excluded | Score |\n|---|---|---|---|---|---|---|---|---|\n' >> "$REPORT_MD"
K=0 S=0 T=0 NC=0 E=0 IG=0 X=0 SC=-
while IFS=$'\t' read -r name k s tm nc e ig x sc; do
  if [ "$name" = ALL ]; then K=$k S=$s T=$tm NC=$nc E=$e IG=$ig X=$x SC=$sc; continue; fi
  printf 'sweep: %s killed=%d survived=%d timeout=%d no-coverage=%d errors=%d ignored=%d excluded=%d score %s\n' "$name" "$k" "$s" "$tm" "$nc" "$e" "$ig" "$x" "$sc"
  report_line "| \`$name\` | $k | $s | $tm | $nc | $e | $ig | $x | $sc |"
done < <(tally)

[ -z "$REPORT" ] || [ ! -f "$WORK/tool-report.json" ] || cp "$WORK/tool-report.json" "$REPORT/$TOOL-report.json"
[ "$SC" != - ] || uncovered "no mutant in $MODULE could be counted (killed, timed out, survived or not covered): nothing was measured"
PCT=$(awk -v k="$K" -v t="$T" -v s="$S" -v n="$NC" 'BEGIN { printf "%d", int(100 * (k + t) / (k + t + s + n)) }')
report_line ""; report_line "**Score:** $SC in \`$MODULE\` (target $THR; detected $((K + T)) of $((K + T + S + NC)) valid mutants)."
printf '%s counts: killed=%d survived=%d timeout=%d no-coverage=%d errors=%d ignored=%d excluded=%d score-pct=%d\n' \
  "$ID" "$K" "$S" "$T" "$NC" "$E" "$IG" "$X" "$PCT"
if awk -v s="$SC" -v t="$THR" 'BEGIN { exit !(s + 0 >= t + 0) }'; then
  evidence "$SC ($MODULE)" pass 0
else
  evidence "$SC ($MODULE)" fail 1
fi
