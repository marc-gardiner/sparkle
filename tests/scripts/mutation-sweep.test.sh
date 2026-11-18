#!/usr/bin/env bash
# Tests for the weekly mutation sweep (ROADMAP.md Phase 87 Wave 4, was Phase 25;
# docs/quality-programme-design.md § The weekly mutation sweep): scripts/mutation-sweep.sh picks one suspect module from
# git (most `fix:` commits in the 28 days to --as-of), mutation-tests it with the tool for its
# ecosystem (StrykerJS, Stryker.NET, mutmut), and prints each survivor, a score per file, a
# counts line and an always-advise evidence line for test-effectiveness. Its config,
# .sparkle/mutation.md, needs a reason on every exclusion. Anything it cannot read is not
# covered, never a pass.
#
# No real mutation tool ever runs. npx, npm, dotnet, mutmut and python3 are stubs first on PATH,
# proven to be what the script finds before any case runs. Each logs its arguments to STUB_LOG
# and writes the report a case gives it (FAKE_REPORT, a mutation-testing-report-schema JSON; for
# mutmut, FAKE_META, a .meta JSON). Every case runs against the REAL registry.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SWEEP="$REPO_ROOT/scripts/mutation-sweep.sh"
CHK="scripts/mutation-sweep.sh"
ASOF=2026-11-08

STUB=$(mktemp -d "$TEST_TMP/mutstub.XXXXXX")
export STUB_LOG="$TEST_TMP/stub.log"
for tool in npx npm dotnet mutmut python3; do
  cat > "$STUB/$tool" <<'EOF'
#!/usr/bin/env bash
me=$(basename "$0")
printf '%s %s\n' "$me" "$*" >> "$STUB_LOG"
case "$me $1" in
  "npm install"|"python3 -m"|"dotnet tool") exit "${FAKE_INSTALL_RC:-0}" ;;
esac
[ -z "${FAKE_HANG:-}" ] || sleep 30
case "$me" in
  npx)
    cfg="$3"
    printf 'mutate: %s\n' "$(jq -c .mutate "$cfg")" >> "$STUB_LOG"
    printf 'runner: %s\n' "$(jq -r .testRunner "$cfg")" >> "$STUB_LOG"
    [ -z "${FAKE_REPORT:-}" ] || cp "$FAKE_REPORT" "$(jq -r .jsonReporter.fileName "$cfg")" ;;
  dotnet)
    while [ $# -gt 0 ]; do [ "$1" = -O ] && out="$2"; shift; done
    if [ -n "${FAKE_REPORT:-}" ]; then mkdir -p "$out/reports"; cp "$FAKE_REPORT" "$out/reports/mutation-report.json"; fi ;;
  mutmut)
    case "$1" in
      run) [ -z "${FAKE_META:-}" ] || { mkdir -p "mutants/$FAKE_META_PATH"; rmdir "mutants/$FAKE_META_PATH"; cp "$FAKE_META" "mutants/$FAKE_META_PATH.meta"; }
           cp setup.cfg "$STUB_LOG.setup.cfg" 2>/dev/null ;;
      show) printf '# %s: survived\n--- src/calc/ops.py\n+++ src/calc/ops.py\n@@ -1,2 +1,2 @@\n def add(a, b):\n-    return a + b\n+    return a - b\n' "$2" ;;
    esac ;;
esac
exit "${FAKE_RC:-0}"
EOF
  chmod +x "$STUB/$tool"
done
SPATH="$STUB:$PATH"

# The stubs must be what the script finds, or a case could run a real tool.
for tool in npx npm dotnet mutmut python3; do
  if [ "$(PATH="$SPATH" command -v "$tool")" != "$STUB/$tool" ]; then
    t "setup: the stub $tool is first on PATH"
    _no "PATH=\"$STUB:\$PATH\" finds $(PATH="$SPATH" command -v "$tool"), not the stub — stopping before anything runs a tool"
    exit 1
  fi
done

# commit_at <repo> <date> <subject> <path>... -- appends a line naming the subject to each
# source path (a file of any other kind is only created when missing, so a config a case wrote
# is kept as written) and commits them with that committer date.
commit_at() {
  local repo="$1" d="$2" s="$3" p; shift 3
  for p in "$@"; do
    mkdir -p "$repo/$(dirname "$p")"
    case "$p" in
      *.ts|*.cs|*.py|*.go) printf '%s\n' "$s" >> "$repo/$p" ;;
      *) [ -e "$repo/$p" ] || printf '%s\n' "$s" > "$repo/$p" ;;
    esac
  done
  git -C "$repo" add -A
  GIT_COMMITTER_DATE="${d}T12:00:00Z" GIT_AUTHOR_DATE="${d}T12:00:00Z" git -C "$repo" commit -qm "$s"
}

# mk_js -- R, a TS project with package.json and the sweep config, whose suspect module is
# src/billing (two fix: commits there, one in src/other).
mk_js() {
  R=$(mk_repo)
  mkdir -p "$R/.sparkle"
  printf '# Mutation sweep config\n# one reason per exclusion\n' > "$R/.sparkle/mutation.md"
  printf '{"name":"x","scripts":{"test":"true"}}\n' > "$R/package.json"
  commit_at "$R" 2026-10-01 "chore: setup" package.json .sparkle/mutation.md
  commit_at "$R" 2026-11-02 "fix: rounding" src/billing/money.ts
  commit_at "$R" 2026-11-03 "fix(billing): the total" src/billing/money.ts
  commit_at "$R" 2026-11-04 "fix: other" src/other/thing.ts
  : > "$STUB_LOG"
}

# report_js <killed|mixed> -- FAKE_REPORT, a StrykerJS report for src/billing/money.ts.
report_js() {
  FAKE_REPORT="$TEST_TMP/report.$1.json"; export FAKE_REPORT
  local s2=Survived s3=NoCoverage
  [ "$1" != killed ] || { s2=Killed; s3=Killed; }
  cat > "$FAKE_REPORT" <<EOF
{"schemaVersion":"2","thresholds":{"high":80,"low":60},"files":{"src/billing/money.ts":{"language":"typescript",
"source":"export function add(a, b) {\n  return a + b;\n}\nexport const log = () => console.log('x');\n",
"mutants":[
{"id":"1","mutatorName":"ArithmeticOperator","replacement":"a - b","location":{"start":{"line":2,"column":10},"end":{"line":2,"column":15}},"status":"Killed"},
{"id":"2","mutatorName":"BlockStatement","replacement":"{}","location":{"start":{"line":1,"column":27},"end":{"line":3,"column":2}},"status":"$s2","coveredBy":["t1"]},
{"id":"3","mutatorName":"StringLiteral","replacement":"\"\"","location":{"start":{"line":4,"column":38},"end":{"line":4,"column":41}},"status":"$s3"},
{"id":"4","mutatorName":"ArithmeticOperator","replacement":"a * b","location":{"start":{"line":2,"column":10},"end":{"line":2,"column":15}},"status":"Timeout"},
{"id":"5","mutatorName":"BooleanLiteral","replacement":"false","location":{"start":{"line":2,"column":3},"end":{"line":2,"column":9}},"status":"CompileError"}
]}}}
EOF
}

# sweep <args>... -- the script from inside R, with the stubs first on PATH.
sweep() { OUTPUT=$(cd "$R" && PATH="$SPATH" bash "$SWEEP" --as-of "$ASOF" "$@" 2>&1); STATUS=$?; }
stub_ran() { grep -aq "^$1 " "$STUB_LOG" 2>/dev/null; }
LAST=""
last_line() { LAST=$(printf '%s\n' "$OUTPUT" | tail -n 1); }

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: --as-of is required"
  mk_js
  OUTPUT=$(cd "$R" && PATH="$SPATH" bash "$SWEEP" . 2>&1); STATUS=$?
  expect_exit 2
  expect_out "usage: mutation-sweep.sh --as-of"

t "usage: a date that is not real is refused"
  OUTPUT=$(cd "$R" && PATH="$SPATH" bash "$SWEEP" --as-of 2026-02-30 . 2>&1); STATUS=$?
  expect_exit 2
  expect_out "is not a real date"

t "usage: there is no override flag"
  sweep --force .
  expect_exit 2
  expect_out "there is no override"

# ---------------------------------------------------------------------------
# Off and n/a: nothing runs
# ---------------------------------------------------------------------------

t "off in quality.md: not covered — off, with its own mode, and no tool runs"
  mk_js; report_js mixed
  printf '# Q\n\n```yaml\ndimensions:\n  - id: test-effectiveness\n    mode: off\n```\n' > "$R/.sparkle/quality.md"
  sweep --quality "$R/.sparkle/quality.md" .
  expect_exit 0
  last_line
  [ "$LAST" = "test-effectiveness | off | $CHK | - | - | not covered — off in quality.md" ] && _ok || _no "last line: $LAST"
  ! stub_ran npx && _ok || _no "a tool ran while off"

t "n/a is skipped with its reason"
  printf '# Q\n\n```yaml\ndimensions:\n  - id: test-effectiveness\n    mode: "n/a — a docs repo"\n```\n' > "$R/.sparkle/quality.md"
  sweep --quality "$R/.sparkle/quality.md" .
  expect_exit 0
  expect_out "test-effectiveness | n/a | $CHK | - | - | skipped — a docs repo"

# ---------------------------------------------------------------------------
# The kept config
# ---------------------------------------------------------------------------

t "config: no .sparkle/mutation.md is not covered, never a pass, and the line is advise"
  mk_js; report_js mixed
  git -C "$R" rm -q .sparkle/mutation.md && git -C "$R" commit -qm "no config"
  sweep .
  expect_exit 2
  expect_out "test-effectiveness | advise | $CHK | - | 0.6 | not covered — no .sparkle/mutation.md"
  ! stub_ran npx && _ok || _no "the tool ran with no config"

t "config: an exclusion with no reason is not covered, naming its line"
  mk_js; report_js mixed
  printf '# config\nexclude: src/billing/gen.ts\n' > "$R/.sparkle/mutation.md"
  sweep .
  expect_exit 2
  expect_out "line 2 of .sparkle/mutation.md is not"
  ! stub_ran npx && _ok || _no "the tool ran over a config with an unreasoned exclusion"

t "config: an empty reason after the dash is refused too"
  printf 'exclude: src/billing/gen.ts —   \n' > "$R/.sparkle/mutation.md"
  sweep .
  expect_exit 2
  expect_out "line 1 of .sparkle/mutation.md is not"

t "config control: an excluded file with a reason is never given to the tool"
  mk_js; report_js mixed
  commit_at "$R" 2026-11-05 "chore: gen" src/billing/gen.ts
  printf 'exclude: src/billing/gen.ts — generated by protoc, not hand-written\n' > "$R/.sparkle/mutation.md"
  sweep .
  grep -aq 'mutate: \["src/billing/money.ts"\]' "$STUB_LOG" && _ok || _no "the mutate list was not just money.ts: $(grep -a mutate: "$STUB_LOG")"

t "config control: the same file, not excluded, is given to the tool"
  printf '# nothing excluded\n' > "$R/.sparkle/mutation.md"
  : > "$STUB_LOG"
  sweep .
  grep -aq 'mutate: \["src/billing/gen.ts","src/billing/money.ts"\]' "$STUB_LOG" && _ok || _no "the mutate list: $(grep -a mutate: "$STUB_LOG")"

# StrykerJS reads `mutate` as globs, so a route file such as app/[id]/page.tsx has to arrive with
# its glob characters escaped, or it matches no file.
t "js: a file name with glob characters reaches StrykerJS escaped"
  R=$(mk_repo); mkdir -p "$R/.sparkle"; printf '# c\n' > "$R/.sparkle/mutation.md"
  printf '{"name":"x","scripts":{"test":"true"}}\n' > "$R/package.json"
  commit_at "$R" 2026-10-01 "chore: setup" package.json .sparkle/mutation.md
  commit_at "$R" 2026-11-02 "fix: route" 'app/x/[id].tsx' 'app/x/(grp).ts'
  : > "$STUB_LOG"
  sweep .
  grep -aqF 'mutate: ["app/x/\\(grp\\).ts","app/x/\\[id\\].tsx"]' "$STUB_LOG" && _ok || _no "the mutate list: $(grep -a mutate: "$STUB_LOG")"

# ---------------------------------------------------------------------------
# The suspect module
# ---------------------------------------------------------------------------

t "module: the most fix: commits in the window wins (src/billing 2, src/other 1)"
  mk_js; report_js mixed
  sweep .
  expect_out "sweep: module src/billing (2 fix: commit(s), 2 commit(s) in the 28 days to $ASOF)"

t "module: fix commits outside the 28-day window do not count"
  mk_js; report_js mixed
  commit_at "$R" 2026-10-10 "fix: old one" src/other/thing.ts
  commit_at "$R" 2026-10-11 "fix: old two" src/other/thing.ts
  sweep .
  expect_out "sweep: module src/billing ("

t "module control: the same fixes inside the window win"
  mk_js; report_js mixed
  commit_at "$R" 2026-11-06 "fix: new one" src/other/thing.ts
  commit_at "$R" 2026-11-07 "fix: new two" src/other/thing.ts
  sweep .
  expect_out "sweep: module src/other (3 fix: commit(s)"

t "module: a commit dated after --as-of is not in the window"
  mk_js; report_js mixed
  commit_at "$R" 2026-11-20 "fix: future one" src/other/thing.ts
  commit_at "$R" 2026-11-21 "fix: future two" src/other/thing.ts
  sweep .
  expect_out "sweep: module src/billing ("

t "module: a tie on fix: commits goes to the most commits of any kind"
  mk_js; report_js mixed
  commit_at "$R" 2026-11-05 "fix: one more" src/other/thing.ts
  commit_at "$R" 2026-11-06 "feat: more" src/other/thing.ts
  sweep .
  expect_out "sweep: module src/other (2 fix: commit(s), 3 commit(s)"

t "module: a subject that only starts with 'fix' is not a fix: commit"
  mk_js; report_js mixed
  commit_at "$R" 2026-11-05 "fixup the docs" src/other/thing.ts
  commit_at "$R" 2026-11-06 "fixes: things" src/other/thing.ts
  sweep .
  expect_out "sweep: module src/billing (2 fix: commit(s)"

t "module: tests are never the suspect (fixes in tests/ and *.test.ts)"
  mk_js; report_js mixed
  for d in 2026-11-05 2026-11-06 2026-11-07; do commit_at "$R" "$d" "fix: test $d" tests/billing.ts src/other/thing.test.ts; done
  sweep .
  expect_out "sweep: module src/billing ("

t "module: a folder whose name is not plain ASCII is chosen like any other (git quotes such paths by default)"
  R=$(mk_repo); mkdir -p "$R/.sparkle"; printf '# c\n' > "$R/.sparkle/mutation.md"
  printf '{}\n' > "$R/package.json"
  commit_at "$R" 2026-10-01 "chore: setup" package.json .sparkle/mutation.md
  commit_at "$R" 2026-11-02 "chore: plain" plain/b.ts
  commit_at "$R" 2026-11-04 "fix: oops" "mod$(printf '\303\251')/a.ts"
  sweep .
  expect_out "sweep: module mod$(printf '\303\251') (1 fix: commit(s)"
  expect_out "sweep: StrykerJS over 1 file(s) of mod$(printf '\303\251')"

t "module: with no fix: commit, the most-changed module wins"
  R=$(mk_repo); mkdir -p "$R/.sparkle"; printf '# c\n' > "$R/.sparkle/mutation.md"
  printf '{}\n' > "$R/package.json"
  commit_at "$R" 2026-10-01 "chore: setup" package.json .sparkle/mutation.md
  commit_at "$R" 2026-11-02 "feat: a" src/a/x.ts
  commit_at "$R" 2026-11-03 "feat: b" src/b/y.ts
  commit_at "$R" 2026-11-04 "feat: b again" src/b/y.ts
  sweep .
  expect_out "sweep: module src/b (0 fix: commit(s), 2 commit(s)"

t "module: no source change in the window is not covered"
  R=$(mk_repo); mkdir -p "$R/.sparkle"; printf '# c\n' > "$R/.sparkle/mutation.md"
  commit_at "$R" 2026-09-01 "fix: long ago" src/a/x.ts .sparkle/mutation.md
  : > "$STUB_LOG"
  sweep .
  expect_exit 2
  expect_out "not covered — no source file changed in the 28 days to $ASOF"

t "module: an ecosystem with no tool (Go) is not covered"
  R=$(mk_repo); mkdir -p "$R/.sparkle"; printf '# c\n' > "$R/.sparkle/mutation.md"
  commit_at "$R" 2026-11-02 "fix: go" pkg/srv/main.go .sparkle/mutation.md
  sweep .
  expect_exit 2
  expect_out "not covered — no mutation tool for the files of pkg/srv (go)"

# ---------------------------------------------------------------------------
# StrykerJS: the reading
# ---------------------------------------------------------------------------

t "js: StrykerJS runs with the command runner, and 2 detected of 4 valid reads 0.50, a fail"
  mk_js; report_js mixed
  sweep .
  expect_exit 1
  expect_out "sweep: StrykerJS over 1 file(s) of src/billing"
  grep -aq '^npx stryker run ' "$STUB_LOG" && _ok || _no "npx stryker run was not called"
  grep -aq '^runner: command$' "$STUB_LOG" && _ok || _no "the test runner was not command"
  expect_out "test-effectiveness counts: killed=1 survived=1 timeout=1 no-coverage=1 errors=1 ignored=0 excluded=0 score-pct=50"
  last_line
  [ "$LAST" = "test-effectiveness | advise | $CHK | 0.50 (src/billing) | 0.6 | fail" ] && _ok || _no "last line: $LAST"

t "js: each survivor has its line, mutator, what the suite missed and a diff snippet"
  expect_out "survivor: src/billing/money.ts:1 BlockStatement — 1 test(s) ran it and passed"
  expect_out "survivor: src/billing/money.ts:4 StringLiteral — no test runs this line"
  expect_out "  | - export const log = () => console.log('x');"
  expect_out '  | + export const log = () => console.log("");'
  expect_no_out "survivor: src/billing/money.ts:2"

t "js: the per-file line counts every state"
  expect_out "sweep: src/billing/money.ts killed=1 survived=1 timeout=1 no-coverage=1 errors=1 ignored=0 excluded=0 score 0.50"

t "js control: every mutant detected reads 1.00, a pass, exit 0"
  mk_js; report_js killed
  sweep .
  expect_exit 0
  last_line
  [ "$LAST" = "test-effectiveness | advise | $CHK | 1.00 (src/billing) | 0.6 | pass" ] && _ok || _no "last line: $LAST"
  expect_no_out "survivor:"

t "js: a line exclusion counts the mutant on that line as excluded, not survived"
  mk_js; report_js mixed
  printf 'exclude: src/billing/money.ts:4 — the log line has no behaviour\n' > "$R/.sparkle/mutation.md"
  sweep .
  expect_exit 0
  expect_out "excluded=1 score-pct=66"
  expect_out "| 0.66 (src/billing) | 0.6 | pass"
  expect_no_out "survivor: src/billing/money.ts:4"

t "js: no package.json above the module is not covered"
  mk_js; report_js mixed
  git -C "$R" rm -q package.json && git -C "$R" commit -qm "no package"
  sweep .
  expect_exit 2
  expect_out "not covered — no package.json at or above src/billing"

t "js: StrykerJS writing no report is not covered, never a pass"
  mk_js; unset FAKE_REPORT
  sweep .
  expect_exit 2
  expect_out "not covered — StrykerJS wrote no report"

t "js: a report that is not a mutation-testing report is not covered"
  mk_js; FAKE_REPORT="$TEST_TMP/bad.json"; export FAKE_REPORT; printf '{"nope":1}\n' > "$FAKE_REPORT"
  sweep .
  expect_exit 2
  expect_out "could not be read as a mutation-testing report"

t "js: a run past --timeout is stopped and not covered"
  mk_js; report_js mixed
  FAKE_HANG=1 sweep --timeout 2 .
  expect_exit 2
  expect_out "not covered — the StrykerJS run did not finish within 2s"

# ---------------------------------------------------------------------------
# The install (docs/quality-programme-design.md § One recorded install) and the pinned tool
# ---------------------------------------------------------------------------

t "install: a failed recorded install is not covered, and the tool never runs"
  mk_js; report_js mixed
  printf '  | npm ERR\ninstall: failed — exit 1\n' > "$TEST_TMP/inst.out"
  sweep --install "$TEST_TMP/inst.out" .
  expect_exit 2
  expect_out "not covered — the recorded Install command did not succeed (exit 1)"
  ! stub_ran npx && _ok || _no "the tool ran after a failed install"

t "install control: install: ok goes on"
  printf 'install: ok\n' > "$TEST_TMP/inst.out"
  sweep --install "$TEST_TMP/inst.out" .
  expect_exit 1
  stub_ran npx && _ok || _no "the tool did not run after install: ok"

t "install-tool: the pinned StrykerJS is installed without saving it"
  mk_js; report_js mixed
  sweep --install-tool .
  grep -aq '^npm install --no-save @stryker-mutator/core@10.1.1$' "$STUB_LOG" && _ok || _no "install line: $(grep -a '^npm' "$STUB_LOG")"

t "install-tool: the tool's install failing is not covered"
  FAKE_INSTALL_RC=1 sweep --install-tool .
  expect_exit 2
  expect_out "not covered — the StrykerJS install failed (exit 1"

t "install-tool control: without the flag nothing is installed"
  : > "$STUB_LOG"
  sweep .
  ! stub_ran npm && _ok || _no "npm ran without --install-tool"

# ---------------------------------------------------------------------------
# --report: the CI artifact
# ---------------------------------------------------------------------------

t "report: the score report and the tool's JSON are written to --report, nowhere in the repo"
  mk_js; report_js mixed
  sweep --report "$TEST_TMP/rep" .
  f="$TEST_TMP/rep/mutation-sweep.md"
  [ -f "$f" ] && _ok || _no "no mutation-sweep.md"
  grep -aq '^| `src/billing/money.ts` | 1 | 1 | 1 | 1 | 1 | 0 | 0 | 0.50 |$' "$f" && _ok || _no "no per-file row in the report"
  grep -aq 'src/billing/money.ts:1 BlockStatement — 1 test(s) ran it and passed' "$f" && _ok || _no "no survivor in the report"
  grep -aq '^\*\*Score:\*\* 0.50 in `src/billing`' "$f" && _ok || _no "no score in the report"
  [ -f "$TEST_TMP/rep/StrykerJS-report.json" ] && _ok || _no "the tool's JSON was not kept beside it"
  [ -z "$(git -C "$R" status --porcelain)" ] && _ok || _no "the run left changes in the repo: $(git -C "$R" status --porcelain)"

# ---------------------------------------------------------------------------
# Stryker.NET
# ---------------------------------------------------------------------------

# mk_net -- R, a C# project: App.sln, src/Billing/Billing.csproj and Money.cs, two fixes.
mk_net() {
  R=$(mk_repo); mkdir -p "$R/.sparkle"; printf '# c\n' > "$R/.sparkle/mutation.md"
  commit_at "$R" 2026-10-01 "chore: setup" App.sln src/Billing/Billing.csproj .sparkle/mutation.md
  commit_at "$R" 2026-11-02 "fix: one" src/Billing/Money.cs
  commit_at "$R" 2026-11-03 "fix: two" src/Billing/Money.cs
  FAKE_REPORT="$TEST_TMP/net.json"; export FAKE_REPORT
  printf '%s\n' '{"schemaVersion":"2","thresholds":{"high":80,"low":60},"files":{"src/Billing/Money.cs":{"language":"cs","source":"a\nb + c\n","mutants":[{"id":"1","mutatorName":"Arithmetic","replacement":"b - c","location":{"start":{"line":2,"column":1},"end":{"line":2,"column":6}},"status":"Killed"},{"id":"2","mutatorName":"Arithmetic","replacement":"b * c","location":{"start":{"line":2,"column":1},"end":{"line":2,"column":6}},"status":"Survived"}]}}}' > "$FAKE_REPORT"
  : > "$STUB_LOG"
}

t "dotnet: Stryker.NET runs on the one solution, the file relative to its project, a JSON report"
  mk_net
  sweep --install-tool .
  expect_exit 1
  grep -aq '^dotnet tool install dotnet-stryker --version 5.0.0 --create-manifest-if-needed$' "$STUB_LOG" && _ok || _no "install: $(grep -a 'dotnet tool' "$STUB_LOG")"
  grep -aq '^dotnet stryker --solution App.sln -m Money.cs -r json -O ' "$STUB_LOG" && _ok || _no "run: $(grep -a 'dotnet stryker' "$STUB_LOG")"
  expect_out "survivor: src/Billing/Money.cs:2 Arithmetic — the suite passed with this change"
  expect_out "| 0.50 (src/Billing) | 0.6 | fail"

t "dotnet: two solution files are not covered"
  mk_net
  commit_at "$R" 2026-10-02 "chore: second" Other.sln
  sweep .
  expect_exit 2
  expect_out "tracks 2 .sln or .slnx files, not one"

# ---------------------------------------------------------------------------
# mutmut
# ---------------------------------------------------------------------------

# mk_py -- R, a Python project with src/calc/ops.py, two fixes; FAKE_META its mutmut results.
mk_py() {
  R=$(mk_repo); mkdir -p "$R/.sparkle"; printf '# c\n' > "$R/.sparkle/mutation.md"
  commit_at "$R" 2026-10-01 "chore: setup" .sparkle/mutation.md
  commit_at "$R" 2026-11-02 "fix: one" src/calc/ops.py
  commit_at "$R" 2026-11-03 "fix: two" src/calc/ops.py
  FAKE_META="$TEST_TMP/ops.meta"; FAKE_META_PATH="src/calc/ops.py"; export FAKE_META FAKE_META_PATH
  printf '%s\n' '{"exit_code_by_key":{"src.calc.ops.x_add__mutmut_1":1,"src.calc.ops.x_add__mutmut_2":0,"src.calc.ops.x_add__mutmut_3":33,"src.calc.ops.x_add__mutmut_4":36,"src.calc.ops.x_add__mutmut_5":null},"durations_by_key":{},"estimated_durations_by_key":{}}' > "$FAKE_META"
  rm -f "$STUB_LOG.setup.cfg"; : > "$STUB_LOG"
}

t "python: mutmut is aimed at the module's files by setup.cfg's only_mutate, and its states read"
  mk_py
  sweep --install-tool .
  expect_exit 1
  grep -aq '^python3 -m pip install mutmut==3.8.1$' "$STUB_LOG" && _ok || _no "install: $(grep -a python3 "$STUB_LOG")"
  grep -aq '^    src/calc/ops.py$' "$STUB_LOG.setup.cfg" && grep -aq '^only_mutate=$' "$STUB_LOG.setup.cfg" && _ok || _no "setup.cfg at run time: $(cat "$STUB_LOG.setup.cfg" 2>/dev/null)"
  expect_out "test-effectiveness counts: killed=1 survived=1 timeout=1 no-coverage=1 errors=0 ignored=1 excluded=0 score-pct=50"
  expect_out "survivor: src/calc/ops.py (src.calc.ops.x_add__mutmut_2, line 1 of its function) — the tests mutmut ran for it passed with this change"
  expect_out "  | +    return a - b"
  expect_out "| 0.50 (src/calc) | 0.6 | fail"

t "python: the setup.cfg the sweep wrote is gone afterwards"
  [ ! -e "$R/setup.cfg" ] && _ok || _no "setup.cfg was left behind"

t "python control: an existing setup.cfg is put back as it was"
  mk_py
  printf '[metadata]\nname = calc\n' > "$R/setup.cfg"; git -C "$R" add setup.cfg; git -C "$R" commit -qm cfg
  sweep .
  [ "$(cat "$R/setup.cfg")" = $'[metadata]\nname = calc' ] && _ok || _no "setup.cfg is now: $(cat "$R/setup.cfg")"

t "python: a project that configures mutmut itself is not covered"
  mk_py
  printf '[tool.mutmut]\nsource_paths = ["src/"]\n' > "$R/pyproject.toml"
  sweep .
  expect_exit 2
  expect_out "pyproject.toml has its own [tool.mutmut] section"
  ! stub_ran mutmut && _ok || _no "mutmut ran"

t "python: a line exclusion in a Python file is not covered (mutmut has no file line)"
  mk_py
  printf 'exclude: src/calc/ops.py:2 — the return\n' > "$R/.sparkle/mutation.md"
  sweep .
  expect_exit 2
  expect_out "mutmut reports a mutant's place in its function"

# ---------------------------------------------------------------------------
# The lines readings-record.sh stores
# ---------------------------------------------------------------------------

t "readings: the evidence and counts lines are in lib/readings.sh's shapes"
  mk_js; report_js mixed
  sweep .
  # shellcheck source=../../scripts/lib/readings.sh
  . "$REPO_ROOT/scripts/lib/readings.sh"
  last_line
  readings_evidence_split "$LAST" && [ "$RL_MODE" = advise ] && [ "$RL_RES" = fail ] && _ok || _no "not an evidence line: $LAST ($RL_WHY)"
  c=$(printf '%s\n' "$OUTPUT" | sed -n 's/^test-effectiveness counts: //p')
  readings_counts_ok "$c" && _ok || _no "not a counts field: $c"
  [ "$(printf '%s\n' "$OUTPUT" | grep -ac '^test-effectiveness ')" = 2 ] && _ok || _no "not exactly one evidence and one counts line"


# ---------------------------------------------------------------------------
# --module <dir>: the hunt names the module; the window and the tally are not read
# ---------------------------------------------------------------------------

# modsweep <args>... -- the script from inside R with --module and no --as-of.
modsweep() { OUTPUT=$(cd "$R" && PATH="$SPATH" bash "$SWEEP" "$@" 2>&1); STATUS=$?; }

# mk_js2 -- like mk_js, but the window picks src/other (three fix: commits against src/billing's two).
mk_js2() {
  mk_js
  commit_at "$R" 2026-11-05 "fix: other two" src/other/thing.ts
  commit_at "$R" 2026-11-06 "fix: other three" src/other/thing.ts
  : > "$STUB_LOG"
}

t "module flag control: without --module the window picks src/other"
  mk_js2; report_js mixed
  sweep .
  expect_out "sweep: module src/other (3 fix: commit(s)"

t "module flag: --module names src/billing, though the window would pick src/other"
  mk_js2; report_js mixed
  modsweep --module src/billing .
  expect_exit 1
  first_line=$(printf '%s\n' "$OUTPUT" | head -n 1)
  [ "$first_line" = "sweep: module src/billing (named with --module)" ] && _ok || _no "first line: $first_line"
  expect_out "sweep: StrykerJS over 1 file(s) of src/billing"
  grep -aq 'mutate: \["src/billing/money.ts"\]' "$STUB_LOG" && _ok || _no "the mutate list: $(grep -a mutate: "$STUB_LOG")"
  last_line
  [ "$LAST" = "test-effectiveness | advise | $CHK | 0.50 (src/billing) | 0.6 | fail" ] && _ok || _no "last line: $LAST"

t "module flag: the counts line and the survivors are the weekly sweep's"
  expect_out "test-effectiveness counts: killed=1 survived=1 timeout=1 no-coverage=1 errors=1 ignored=0 excluded=0 score-pct=50"
  expect_out "survivor: src/billing/money.ts:1 BlockStatement"

t "module flag: --as-of beside --module changes nothing about the module"
  mk_js2; report_js mixed
  sweep --module src/billing .
  expect_out "sweep: module src/billing (named with --module)"
  expect_no_out "fix: commit(s)"

t "module flag: no source file in the window is not an error (the weekly sweep stops there)"
  R=$(mk_repo); mkdir -p "$R/.sparkle"; printf '# c\n' > "$R/.sparkle/mutation.md"
  printf '{}\n' > "$R/package.json"
  commit_at "$R" 2026-01-02 "fix: long ago" src/old/a.ts package.json .sparkle/mutation.md
  report_js mixed; : > "$STUB_LOG"
  sweep .
  expect_exit 2
  expect_out "not covered — no source file changed in the 28 days"
  modsweep --module src/old .
  expect_out "sweep: module src/old (named with --module)"
  expect_no_out "not covered"
  stub_ran npx && _ok || _no "the tool did not run"

t "module flag: a missing .sparkle/mutation.md excludes nothing, it is not 'not covered'"
  mk_js; report_js mixed
  commit_at "$R" 2026-11-05 "chore: gen" src/billing/gen.ts
  git -C "$R" rm -q .sparkle/mutation.md && git -C "$R" commit -qm "no config"
  : > "$STUB_LOG"
  modsweep --module src/billing .
  expect_exit 1
  expect_no_out "not covered"
  grep -aq 'mutate: \["src/billing/gen.ts","src/billing/money.ts"\]' "$STUB_LOG" && _ok || _no "the mutate list: $(grep -a mutate: "$STUB_LOG")"

t "module flag: a present config is still read, and a line that is not a rule is not covered"
  mk_js; report_js mixed
  printf '# config\nexclude: src/billing/gen.ts\n' > "$R/.sparkle/mutation.md"
  : > "$STUB_LOG"
  modsweep --module src/billing .
  expect_exit 2
  expect_out "line 2 of .sparkle/mutation.md is not"
  ! stub_ran npx && _ok || _no "the tool ran over a malformed config"

t "module flag: a present config's exclusion is still kept"
  mk_js; report_js mixed
  commit_at "$R" 2026-11-05 "chore: gen" src/billing/gen.ts
  printf 'exclude: src/billing/gen.ts — generated by protoc, not hand-written\n' > "$R/.sparkle/mutation.md"
  : > "$STUB_LOG"
  modsweep --module src/billing .
  grep -aq 'mutate: \["src/billing/money.ts"\]' "$STUB_LOG" && _ok || _no "the mutate list: $(grep -a mutate: "$STUB_LOG")"

t "module flag: a trailing slash is removed"
  mk_js; report_js mixed
  modsweep --module src/billing/ .
  expect_out "sweep: module src/billing (named with --module)"
  expect_out "sweep: StrykerJS over 1 file(s) of src/billing"

t "module flag: . is the files of the root"
  mk_js; report_js mixed
  commit_at "$R" 2026-11-05 "chore: root" index.ts
  : > "$STUB_LOG"
  modsweep --module . .
  expect_out "sweep: module . (named with --module)"
  grep -aq 'mutate: \["index.ts"\]' "$STUB_LOG" && _ok || _no "the mutate list: $(grep -a mutate: "$STUB_LOG")"

t "module flag: a folder with no tracked source file is not covered, with today's text"
  mk_js; report_js mixed
  modsweep --module src/nowhere .
  expect_exit 2
  expect_out "not covered — the module src/nowhere has no tracked source file at HEAD any more"

t "module flag: an absolute path is refused, and no tool runs"
  mk_js; report_js mixed
  modsweep --module /src/billing .
  expect_exit 2
  expect_out "not a repo-relative folder"
  ! stub_ran npx && _ok || _no "a tool ran"

t "module flag: a '..' part is refused"
  modsweep --module src/../billing .
  expect_exit 2
  expect_out "holds a '..' part"
  modsweep --module .. .
  expect_exit 2

t "module flag: a drive-letter path is refused"
  modsweep --module C:/src .
  expect_exit 2
  expect_out "not a repo-relative folder"

t "module flag: it needs a value"
  modsweep --module
  expect_exit 2
  expect_out "--module takes a folder"

t "module flag: with --as-of, a date that is not real is still refused"
  sweep --module src/billing --as-of 2026-02-30 .
  expect_exit 2
  expect_out "is not a real date"

t "module flag: neither --as-of nor --module is the usage error"
  OUTPUT=$(cd "$R" && PATH="$SPATH" bash "$SWEEP" . 2>&1); STATUS=$?
  expect_exit 2
  expect_out "--module <dir>"

t "module flag: off in quality.md still ends the run with no tool"
  mk_js; report_js mixed
  printf '# Q\n\n```yaml\ndimensions:\n  - id: test-effectiveness\n    mode: off\n```\n' > "$R/.sparkle/quality.md"
  : > "$STUB_LOG"
  modsweep --module src/billing --quality "$R/.sparkle/quality.md" .
  expect_exit 0
  expect_out "not covered — off in quality.md"
  ! stub_ran npx && _ok || _no "a tool ran while off"

t "module flag: --report with no --as-of titles the report by the module"
  mk_js; report_js mixed
  modsweep --module src/billing --report "$TEST_TMP/modrep" .
  [ "$(head -n 1 "$TEST_TMP/modrep/mutation-sweep.md")" = "# Mutation sweep, module src/billing" ] && _ok || _no "title: $(head -n 1 "$TEST_TMP/modrep/mutation-sweep.md")"
  grep -aq 'Module: `src/billing`, named with --module.' "$TEST_TMP/modrep/mutation-sweep.md" && _ok || _no "the report does not say the module was named"
