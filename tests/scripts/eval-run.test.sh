#!/usr/bin/env bash
# Tests for the eval runner (ROADMAP.md Phase 87 Wave 4, the AI-specific family;
# docs/quality-programme-design.md § The AI-specific family, design pass and § The eval runner): scripts/eval-run.sh runs the one eval command
# a project declares in .sparkle/profile.md § Commands § Evals and reads its `pass|fail <case-id> [tags]`
# lines; scripts/lib/eval-grounding.sh counts the cases tagged grounding; and
# scripts/quality-evidence.sh turns the run's record into output-accuracy-evals' and grounding's
# evidence lines.
#
# Each case is a fresh repo L with a committed baseline. Its profile.md declares
# `bash stub.sh`, a stub that prints whatever .sparkle/cases.txt holds: never a model, never the network.
# The task is a task that drops spec that flags `LLM Integration: Yes`, so the phase is LLM work unless a
# case says not. quality.md sits outside the repo and turns both dimensions on unless a case says
# not.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
ER="$REPO_ROOT/scripts/eval-run.sh"
QE="$REPO_ROOT/scripts/quality-evidence.sh"
TOPO="$REPO_ROOT/scripts/quality-topology-check.sh"

gc() { git -C "$1" -c user.name=t -c user.email=t@example.com "${@:2}"; }

# mk_q <entry lines> -- a quality.md outside the repo; sets Q.
mk_q() {
  Q=$(mktemp "$TEST_TMP/q.XXXXXX")
  printf '# Quality\n\n```yaml\ndimensions:\n%s\n```\n' "$1" > "$Q"
}
Q_ON='  - id: output-accuracy-evals
    mode: enforce
  - id: grounding
    mode: enforce'

# mk_l [<case lines>] -- a fresh L whose stub prints <case lines>. Sets L, TK.
#   CMD=<line>    the command profile.md declares (default `bash stub.sh`; a [placeholder] for none)
#   LLM=no        the task file does not flag an LLM integration
mk_l() {
  L=$(mktemp -d "$TEST_TMP/l.XXXXXX")
  git -C "$L" init -q
  git -C "$L" config core.autocrlf false
  mkdir -p "$L/.sparkle/tasks"
  printf 'cat .sparkle/cases.txt\n' > "$L/stub.sh"
  printf '%s' "${1-}" > "$L/.sparkle/cases.txt"
  {
    printf '# Project profile\n\n## Commands\n### Build\n```bash\n# Build all components\nmake\n```\n'
    printf '### Evals\n```bash\n# One command; prints one pass|fail <case-id> [<tag>...] line per case\n%s\n```\n\n## Known Failures\n' "${CMD-bash stub.sh}"
  } > "$L/.sparkle/profile.md"
  gc "$L" add -A && gc "$L" commit -qm base
  TK="$L/.sparkle/tasks/ev.md"
  printf -- '---\nslug: ev\n---\n# Task: ev\n\n' > "$TK"
  [ "${LLM:-yes}" = no ] || printf -- '- **LLM Integration**: Yes\n\n' >> "$TK"
  printf -- '## Trust Ledger\n\n```yaml\n- phase: -\n' >> "$TK"
  local vdef='  verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}'
  printf -- '%s\n' "${VLINE:-$vdef}" >> "$TK"
  printf -- '  standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: yes, api_security: n/a, llm_security: pass}\n' >> "$TK"
  printf -- '  adversarial: CLEAN {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nafter\n' >> "$TK"
}

# Run from the test's temp folder, never from L: the script must find L's files itself.
run_er() { run_cmd bash -c 'cd "$1" && shift && bash "$@"' _ "$TEST_TMP" "$ER" --quality "$Q" --task "$TK" "$@" "$L"; }
run_read() { run_cmd bash "$ER" --read "$1" --quality "$Q" --task "$TK" "$L"; }
# run_qe -- write L's evidence lines; OAE and GRD are the two lines.
run_qe() {
  OUTPUT=$(cd "$L" && bash "$QE" --quality "$Q" "$TK" - 2>&1); STATUS=$?
  OAE=$(grep 'output-accuracy-evals |' "$TK" | tr -d '\r')
  GRD=$(grep '  - grounding |' "$TK" | tr -d '\r')
}
expect_line() { # <got> <want>
  [ "$1" = "$2" ] && _ok || _no "evidence line" "want: $2
got:  $1
$OUTPUT"
}

lines() { printf '%s\n' "$@"; }
NINE_ONE=$(lines "pass c1" "pass c2" "pass c3" "pass c4" "pass c5" "pass c6" "pass c7" "pass c8" "pass c9" "fail c10")

# ---------------------------------------------------------------------------
# The readings: all cases, and the cases tagged grounding
# ---------------------------------------------------------------------------

t "ratio: 9 of 10 cases passed is 0.9000, and no grounding case is said"
  mk_q "$Q_ON"; mk_l "$NINE_ONE"
  run_er
  expect_exit 0
  expect_out "evals: 9 of 10 case(s) passed (0.9000); grounding: no case tagged grounding"

t "grounding: only the cases tagged exactly grounding count (grounding-ish does not)"
  mk_q "$Q_ON"; mk_l "$(lines "pass a grounding" "fail b grounding" "pass c" "fail d grounding-ish")"
  run_er
  expect_exit 0
  expect_out "evals: 2 of 4 case(s) passed (0.5000); grounding: 1 of 2 (0.5000)"

t "grounding: a tag among several, and after tokens=, still counts"
  mk_q "$Q_ON"; mk_l "$(lines "pass a aitg-app-11 grounding" "pass b tokens=5 grounding" "fail c grounding x")"
  run_er
  expect_out "grounding: 2 of 3 (0.6666)"

t "ratio: floored to four places, never rounded up (2 of 3 is 0.6666)"
  mk_q "$Q_ON"; mk_l "$(lines "pass a" "pass b" "fail c")"
  run_er
  expect_out "2 of 3 case(s) passed (0.6666)"

t "tokens: summed when every line has them"
  mk_q "$Q_ON"; mk_l "$(lines "pass a tokens=10" "fail b grounding tokens=20")"
  run_er
  expect_out "evals: 1 of 2 case(s) passed (0.5000); grounding: 0 of 1 (0.0000); tokens: 30"

t "tokens: not summed when a line has none"
  mk_q "$Q_ON"; mk_l "$(lines "pass a tokens=10" "pass b")"
  run_er
  expect_exit 0
  expect_no_out "tokens:"

t "words may be separated by tabs and runs of spaces"
  mk_q "$Q_ON"; mk_l "$(printf 'pass\ta   grounding\nfail  b\n')"
  run_er
  expect_out "evals: 1 of 2 case(s) passed (0.5000); grounding: 1 of 1 (1.0000)"

# ---------------------------------------------------------------------------
# What is never a reading: not covered, exit 1
# ---------------------------------------------------------------------------

t "a line in another shape is not covered, never a reading (PASS is not pass)"
  mk_q "$Q_ON"; mk_l "$(lines "pass a" "PASS b")"
  run_er
  expect_exit 1
  expect_out "evals: not covered — line 2 of the eval command's output is not a case line (not \`pass|fail <case-id> [<tag>...]\`): 'PASS b'"

t "a verdict with no case id is not covered"
  mk_q "$Q_ON"; mk_l "pass"
  run_er
  expect_exit 1
  expect_out "line 1 of the eval command's output is not a case line"

t "a blank line is not a case line either"
  mk_q "$Q_ON"; mk_l "$(printf 'pass a\n\npass b')"
  run_er
  expect_exit 1
  expect_out "line 2 of the eval command's output is not a case line"

t "a case id that starts with punctuation is not covered"
  mk_q "$Q_ON"; mk_l "pass -a"
  run_er
  expect_exit 1
  expect_out "(the case id is not letters, digits and . _ : / -)"

t "a case id with path and colon characters is read"
  mk_q "$Q_ON"; mk_l "pass suite/aitg:app-11.v2_x"
  run_er
  expect_exit 0
  expect_out "1 of 1 case(s) passed (1.0000)"

t "a key=value word is a field, never a tag: grounding=1 is not the grounding tag"
  mk_q "$Q_ON"; mk_l "$(lines "pass a model=x grounding=1" "pass b grounding")"
  run_er
  expect_exit 0
  expect_out "evals: 2 of 2 case(s) passed (1.0000); grounding: 1 of 1 (1.0000)"
  t "an unknown field is kept in the raw lines"
  grep -q '^pass a model=x grounding=1$' "$L/.git/sparkle-reports/ev/evals.txt" && _ok || _no "the raw line was not kept"

t "the fixture's example line reads (the format of docs/quality-programme-design.md § The AI-specific family, design pass, with tokens=)"
  mk_q "$Q_ON"; mk_l "pass invented-entity grounding tokens=42"
  run_er
  expect_out "evals: 1 of 1 case(s) passed (1.0000); grounding: 1 of 1 (1.0000); tokens: 42"

t "a field with no value, or no key, is not covered"
  mk_q "$Q_ON"; mk_l "pass a model="
  run_er
  expect_exit 1
  expect_out "(a field is not <key>=<value>)"
  mk_l "pass a =x"
  run_er
  expect_exit 1
  expect_out "(a field is not <key>=<value>)"

t "a tag that is not a word is not covered"
  mk_q "$Q_ON"; mk_l "pass a gr*und"
  run_er
  expect_exit 1
  expect_out "(a tag is not letters, digits and . _ -)"

t "tokens= that is not a whole number is not covered"
  mk_q "$Q_ON"; mk_l "pass a tokens=12k"
  run_er
  expect_exit 1
  expect_out "(tokens= takes a whole number)"

t "tokens= twice is not covered"
  mk_q "$Q_ON"; mk_l "pass a tokens=1 tokens=2"
  run_er
  expect_exit 1
  expect_out "(tokens= appears twice)"

t "a case id twice is not covered: a repeated case is one line"
  mk_q "$Q_ON"; mk_l "$(lines "pass a" "pass b" "pass a")"
  run_er
  expect_exit 1
  expect_out "line 3 of the eval command's output is not a case line (case a appears twice)"

t "no lines is not covered"
  mk_q "$Q_ON"; mk_l ""
  run_er
  expect_exit 1
  expect_out "evals: not covered — the eval command printed no case lines"

t "a non-zero exit WITH lines is read, and the exit is named (a failing case often sets it)"
  CMD='bash stub.sh; exit 1' mk_l "$(lines "pass a" "fail b")"
  mk_q "$Q_ON"
  run_er
  expect_exit 0
  expect_out "evals: 1 of 2 case(s) passed (0.5000); grounding: no case tagged grounding; the command exited 1"

t "a non-zero exit with no lines is not covered, with its last error line"
  CMD='echo "ANTHROPIC_API_KEY is not set" >&2; exit 3' mk_l ""
  mk_q "$Q_ON"
  run_er
  expect_exit 1
  expect_out "evals: not covered — the eval command exited 3 and printed no case lines: ANTHROPIC_API_KEY is not set"

t "a command that outruns the timeout is stopped and not covered"
  CMD='echo "pass a"; sleep 30' mk_l ""
  mk_q "$Q_ON"
  start=$SECONDS
  run_er --timeout 1
  expect_exit 1
  expect_out "evals: not covered — the eval command did not finish within 1s and was stopped"
  t "the timeout returns promptly, not after the command's own 30s"
  if [ $((SECONDS - start)) -lt 20 ]; then _ok; else _no "took $((SECONDS - start))s"; fi

t "no command declared (the placeholder) is not covered"
  CMD='[Your command, e.g., python -m evals --sparkle-lines]' mk_l ""
  mk_q "$Q_ON"
  run_er
  expect_exit 1
  expect_out "evals: not covered — no eval command in .sparkle/profile.md § Commands § Evals"

t "two command lines are refused: the command is one line"
  CMD=$'bash stub.sh\nbash stub.sh' mk_l "pass a"
  mk_q "$Q_ON"
  run_er
  expect_exit 1
  expect_out "declares 2 command lines"

t "only stdout is read; the command's stderr is not"
  CMD='bash stub.sh; echo "fail z" >&2' mk_l "pass a"
  mk_q "$Q_ON"
  run_er
  expect_exit 0
  expect_out "evals: 1 of 1 case(s) passed (1.0000)"

t "stdin is closed: a command that reads it gets nothing and does not hang"
  CMD='read -r x; echo "pass got-${x:-nothing}"' mk_l ""
  mk_q "$Q_ON"
  # The script itself is given a line on stdin; the command must not see it.
  OUTPUT=$(printf 'leak\n' | bash "$ER" --quality "$Q" --task "$TK" --timeout 20 "$L" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "1 of 1 case(s) passed"
  grep -q '^pass got-nothing$' "$L/.git/sparkle-reports/ev/evals.txt" && _ok || _no "the command read from stdin"

t "the command runs from the checkout root"
  CMD='test -f stub.sh && echo "pass at-root"' mk_l ""
  mk_q "$Q_ON"
  run_er
  expect_exit 0
  expect_out "1 of 1 case(s) passed"

# ---------------------------------------------------------------------------
# Whether the phase is eval work
# ---------------------------------------------------------------------------

t "both dimensions off (the default) is skipped, and the command is not run"
  mk_q '  - id: code-security
    mode: enforce'
  CMD='touch ran.flag; bash stub.sh' mk_l "pass a"
  run_er
  expect_exit 0
  expect_out "evals: skipped — output-accuracy-evals is off and grounding is off in quality.md"
  [ ! -e "$L/ran.flag" ] && _ok || _no "the command ran"

t "grounding alone on is enough to run"
  mk_q '  - id: grounding
    mode: advise'
  mk_l "pass a grounding"
  run_er
  expect_exit 0
  expect_out "grounding: 1 of 1 (1.0000)"

t "a phase with no LLM surface is skipped, and the command is not run"
  mk_q "$Q_ON"; CMD='touch ran.flag; bash stub.sh' LLM=no mk_l "pass a"
  printf 'x = 1\n' > "$L/lib.py"
  run_er
  expect_exit 0
  expect_out "evals: skipped — the phase touches no LLM surface"
  [ ! -e "$L/ran.flag" ] && _ok || _no "the command ran"

t "an SDK import in a changed file is LLM work, without the task flag, read from the checkout"
  mk_q "$Q_ON"; LLM=no mk_l "pass a"
  printf 'import anthropic\n' > "$L/agent.py"
  run_er
  expect_exit 0
  expect_out "evals: 1 of 1 case(s) passed (1.0000)"

# ---------------------------------------------------------------------------
# --tag phase: the cases a phase runs (ROADMAP.md Phase 111)
# ---------------------------------------------------------------------------

TAGGED=$(lines "pass a phase" "fail b phase grounding" "pass c" "fail d grounding" "fail e")

t "--tag phase counts only the cases tagged phase, and says so"
  mk_q "$Q_ON"; mk_l "$TAGGED"
  run_er --tag phase
  expect_exit 0
  expect_out "evals: 1 of 2 case(s) passed (0.5000); grounding: 0 of 1 (0.0000); only cases tagged phase"

t "--tag phase: grounding is counted within the phase cases, not outside them"
  mk_q "$Q_ON"; mk_l "$(lines "pass a phase" "pass b phase" "fail g grounding")"
  run_er --tag phase
  expect_out "evals: 2 of 2 case(s) passed (1.0000); grounding: no case tagged grounding; only cases tagged phase"

t "--tag phase: no case tagged phase counts every case, and the line says so"
  mk_q "$Q_ON"; mk_l "$NINE_ONE"
  run_er --tag phase
  expect_exit 0
  expect_out "evals: 9 of 10 case(s) passed (0.9000); grounding: no case tagged grounding; no case tagged phase, so every case counted"

t "--tag phase: a tag that only starts with phase (phases, phase-2) is not the phase tag"
  mk_q "$Q_ON"; mk_l "$(lines "pass a phase" "fail b phases" "fail c phase-2")"
  run_er --tag phase
  expect_exit 0
  expect_out "evals: 1 of 1 case(s) passed (1.0000)"

t "--tag phase: tokens are summed over the counted cases only"
  mk_q "$Q_ON"; mk_l "$(lines "pass a phase tokens=10" "pass b tokens=99")"
  run_er --tag phase
  expect_out "tokens: 10;"

t "--tag phase: tokens are not summed when a counted case has none"
  mk_q "$Q_ON"; mk_l "$(lines "pass a phase tokens=10" "pass b phase" "pass c tokens=5")"
  run_er --tag phase
  expect_exit 0
  expect_out "evals: 2 of 2 case(s) passed (1.0000)"
  expect_no_out "tokens:"

t "no --tag: the run counts every case and names no tag, as before"
  mk_q "$Q_ON"; mk_l "$TAGGED"
  run_er
  expect_out "evals: 2 of 5 case(s) passed (0.4000); grounding: 0 of 2 (0.0000)"
  expect_no_out "tagged phase"

t "--tag takes one tag word, and --read takes no --tag"
  mk_q "$Q_ON"; mk_l "pass a"
  run_cmd bash "$ER" --tag "bad tag" --quality "$Q" --task "$TK" "$L"
  expect_exit 2
  run_cmd bash "$ER" --read grounding --tag phase --quality "$Q" --task "$TK" "$L"
  expect_exit 2

t "--read counts the same subset the --tag phase run kept"
  mk_q "$Q_ON"; mk_l "$TAGGED"
  run_er --tag phase
  run_read output-accuracy-evals
  expect_exit 0
  expect_out "evals: 0.5000 — 1 of 2 case(s) passed (only cases tagged phase)"
  run_read grounding
  expect_exit 0
  expect_out "evals: 0.0000 — 0 of 1 case(s) tagged grounding passed (only cases tagged phase)"

t "--read after a --tag phase run with no phase case reads every case, with the note"
  mk_q "$Q_ON"; mk_l "$NINE_ONE"
  run_er --tag phase
  run_read output-accuracy-evals
  expect_out "evals: 0.9000 — 9 of 10 case(s) passed (no case tagged phase, so every case counted)"

t "--read after a run with no --tag reads every case, no note"
  mk_q "$Q_ON"; mk_l "$TAGGED"
  run_er
  run_read output-accuracy-evals
  expect_out "evals: 0.4000 — 2 of 5 case(s) passed"
  expect_no_out "tagged phase"

# ---------------------------------------------------------------------------
# --read: the record the verifier's run kept
# ---------------------------------------------------------------------------

t "--read output-accuracy-evals recomputes the ratio from the lines the run kept for HEAD"
  mk_q "$Q_ON"; mk_l "$NINE_ONE"
  run_er
  printf 'fail x\n' > "$L/.sparkle/cases.txt"
  run_read output-accuracy-evals
  expect_exit 0
  expect_out "evals: 0.9000 — 9 of 10 case(s) passed"

t "--read grounding reads the cases tagged grounding"
  mk_q "$Q_ON"; mk_l "$(lines "pass a grounding" "pass b grounding" "fail c grounding" "fail d grounding" "pass e")"
  run_er
  run_read grounding
  expect_exit 0
  expect_out "evals: 0.5000 — 2 of 4 case(s) tagged grounding passed"

t "--read grounding with no case tagged grounding is not covered"
  mk_q "$Q_ON"; mk_l "$NINE_ONE"
  run_er
  run_read grounding
  expect_exit 1
  expect_out "evals: not covered — no case is tagged grounding"

t "--read with no run on record is not covered"
  mk_q "$Q_ON"; mk_l "pass a"
  run_read output-accuracy-evals
  expect_exit 1
  expect_out "evals: not covered — no eval run is recorded for this phase"

t "--read of a run kept for another commit is not covered"
  mk_q "$Q_ON"; mk_l "pass a"
  run_er
  gc "$L" commit -qm next --allow-empty
  run_read output-accuracy-evals
  expect_exit 1
  expect_out "not HEAD"

t "--read of a run kept before code changed (HEAD has not moved) is not covered"
  mk_q "$Q_ON"; mk_l "pass a"
  run_er
  printf '# changed after the run\n' >> "$L/stub.sh"
  run_read output-accuracy-evals
  expect_exit 1
  expect_out "evals: not covered — the code changed after the eval run the verifier kept"

t "--read of a run kept before a change under .sparkle/ still reads it"
  mk_q "$Q_ON"; mk_l "pass a"
  run_er
  printf 'note\n' > "$L/.sparkle/notes.md"
  run_read output-accuracy-evals
  expect_exit 0
  expect_out "evals: 1.0000 — 1 of 1 case(s) passed"

t "--read copies a run that was not covered"
  mk_q "$Q_ON"; mk_l "$(lines "pass a" "maybe b")"
  run_er
  run_read output-accuracy-evals
  expect_exit 1
  expect_out "evals: not covered — line 2 of the eval command's output is not a case line"

t "--read of a dimension that is off is skipped, even when the other one ran"
  mk_q '  - id: grounding
    mode: enforce'
  mk_l "pass a grounding"
  run_er
  run_read output-accuracy-evals
  expect_exit 0
  expect_out "evals: skipped — output-accuracy-evals is off in quality.md"

t "--read takes one of the two dimensions, and no --timeout"
  mk_q "$Q_ON"; mk_l "pass a"
  run_cmd bash "$ER" --read latency --task "$TK" "$L"
  expect_exit 2
  run_cmd bash "$ER" --read grounding --timeout 5 --task "$TK" "$L"
  expect_exit 2

# ---------------------------------------------------------------------------
# The registry, the topology check and the proposal
# ---------------------------------------------------------------------------

t "enforce: both have a checker now, so enforce passes"
  mk_q "$Q_ON"
  run_cmd bash "$TOPO" "$Q"
  expect_exit 0
  expect_no_out "enforce   "

t "--effective: both per-phase, threshold 0.9, off by default"
  run_cmd bash "$TOPO" --effective
  expect_exit 0
  expect_out "output-accuracy-evals	off	default	0.9	scripts/eval-run.sh	off	per-phase"
  expect_out "grounding	off	default	0.9	scripts/lib/eval-grounding.sh	off	per-phase"

t "propose: an LLM surface lists both as needing the eval command first; with it, proposes both"
  run_cmd bash "$TOPO" --propose llm
  expect_exit 0
  expect_no_out "  - id: output-accuracy-evals"
  expect_no_out "  - id: grounding"
  n=$(printf '%s\n' "$OUTPUT" | grep -c 'needs the eval command in profile.md § Commands § Evals')
  [ "$n" = 2 ] && _ok || _no "the eval-command note appears $n time(s), not 2" "$OUTPUT"
  run_cmd bash "$TOPO" --propose llm --have output-accuracy-evals,grounding
  expect_out "  - id: output-accuracy-evals"
  expect_out "  - id: grounding"

t "propose: control, no LLM surface proposes neither"
  run_cmd bash "$TOPO" --propose api
  expect_no_out "id: output-accuracy-evals"
  expect_no_out "id: grounding"
  expect_no_out "needs the eval command"

# ---------------------------------------------------------------------------
# The evidence lines (scripts/quality-evidence.sh)
# ---------------------------------------------------------------------------

t "evidence: 0.9000 meets the 0.9 threshold (higher is better), named for the runner"
  mk_q "$Q_ON"; mk_l "$(lines "pass c1" "pass c2" "pass c3" "pass c4" "pass c5" "pass c6" "pass c7" "pass c8" "pass c9 grounding" "fail c10 grounding")"
  run_er
  run_qe
  expect_exit 0
  expect_line "$OAE" "    - output-accuracy-evals | enforce | scripts/eval-run.sh | 0.9000 | 0.9 | pass"
  expect_line "$GRD" "    - grounding | enforce | scripts/lib/eval-grounding.sh | 0.5000 | 0.9 | fail"

t "evidence: 0.8888 is under 0.9 and fails"
  mk_q "$Q_ON"; mk_l "$(lines "pass a" "pass b" "pass c" "pass d" "pass e" "pass f" "pass g" "pass h" "fail i")"
  run_er
  run_qe
  expect_line "$OAE" "    - output-accuracy-evals | enforce | scripts/eval-run.sh | 0.8888 | 0.9 | fail"
  expect_line "$GRD" "    - grounding | enforce | scripts/lib/eval-grounding.sh | - | 0.9 | not covered — no case is tagged grounding: the eval suite holds no grounding case (AITG-APP-11)"

t "evidence: no verifier run is not covered, never a pass"
  mk_q "$Q_ON"; mk_l "pass a"
  run_qe
  expect_line "$OAE" "    - output-accuracy-evals | enforce | scripts/eval-run.sh | - | 0.9 | not covered — no eval run is recorded for this phase: build-verifier-agent runs scripts/eval-run.sh in the verifier"

t "evidence: a phase with no LLM surface reads skipped"
  mk_q "$Q_ON"; LLM=no mk_l "pass a"
  printf 'x = 1\n' > "$L/lib.py"
  run_qe
  expect_line "$OAE" "    - output-accuracy-evals | enforce | scripts/eval-run.sh | - | 0.9 | skipped — the phase touches no LLM surface (1 files checked, 1 skipped as docs, 0 not found; no LLM or agent SDK import, LLM endpoint or tool-calling loop; the task file does not declare LLM Integration: Yes)"

t "evidence: a dropped verifier step reads skipped"
  VLINE='  verifier: skipped — docs only' mk_l "pass a"
  sed -i 's/^slug: ev$/slug: ev\ndropped: [verifier: docs only]/' "$TK"
  mk_q "$Q_ON"
  run_qe
  expect_line "$GRD" "    - grounding | enforce | scripts/lib/eval-grounding.sh | - | 0.9 | skipped — verifier dropped: docs only"

t "evidence: a verifier step the task file calls skipped, with no drop approved, is not covered"
  VLINE='  verifier: skipped — docs only' mk_l "pass a"
  mk_q "$Q_ON"
  run_qe
  expect_line "$OAE" "    - output-accuracy-evals | enforce | scripts/eval-run.sh | - | 0.9 | not covered — verifier was not run and Scout did not drop it"

t "evidence: a raised threshold is read from quality.md"
  mk_q '  - id: output-accuracy-evals
    mode: advise
    threshold: "1"'
  mk_l "$NINE_ONE"
  run_er
  run_qe
  expect_line "$OAE" "    - output-accuracy-evals | advise | scripts/eval-run.sh | 0.9000 | 1 | fail"
