#!/usr/bin/env bash
# Tests for the nightly eval run (ROADMAP.md Phase 111; docs/quality-programme-design.md § Scheduled readings get a home and
# 62): scripts/eval-nightly.sh runs the one eval command a project declares in
# .sparkle/profile.md § Commands § Evals, over the FULL set of cases (build's verifier runs only the cases
# tagged `phase`), and prints one evidence line for output-accuracy-evals and one for grounding, in
# the shape scripts/readings-record.sh stores.
#
# Each case is a fresh repo L. Its profile.md declares `bash stub.sh`, a stub that prints
# whatever cases.txt holds: never a model, never the network. quality.md sits outside the repo and
# turns both dimensions on unless a case says not.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
EN="$REPO_ROOT/scripts/eval-nightly.sh"
# shellcheck source=../../scripts/lib/readings.sh
. "$REPO_ROOT/scripts/lib/readings.sh"

# mk_q <entry lines> -- a quality.md outside the repo; sets Q.
mk_q() {
  Q=$(mktemp "$TEST_TMP/q.XXXXXX")
  printf '# Quality\n\n```yaml\ndimensions:\n%s\n```\n' "$1" > "$Q"
}
Q_ON='  - id: output-accuracy-evals
    mode: enforce
  - id: grounding
    mode: enforce'

# mk_l [<case lines>] -- a fresh L whose stub prints <case lines>. Sets L.
#   CMD=<line>   the command profile.md declares (default `bash stub.sh`; a [placeholder] for none)
mk_l() {
  L=$(mktemp -d "$TEST_TMP/l.XXXXXX")
  git -C "$L" init -q
  mkdir -p "$L/.sparkle"
  printf 'cat cases.txt\n' > "$L/stub.sh"
  printf '%s' "${1-}" > "$L/cases.txt"
  {
    printf '# Project profile\n\n## Commands\n### Build\n```bash\nmake\n```\n'
    printf '### Evals\n```bash\n# One command; prints one pass|fail <case-id> [<tag>...] line per case\n%s\n```\n\n## Known Failures\n' "${CMD-bash stub.sh}"
  } > "$L/.sparkle/profile.md"
}

# Run from the test's temp folder, never from L: the script must find L's files itself.
run_en() { run_cmd bash -c 'cd "$1" && shift && bash "$@"' _ "$TEST_TMP" "$EN" --quality "$Q" "$@" "$L"; }
oae() { printf '%s\n' "$OUTPUT" | grep '^output-accuracy-evals |' | tr -d '\r'; }
grd() { printf '%s\n' "$OUTPUT" | grep '^grounding |' | tr -d '\r'; }
expect_line() { # <got> <want>
  [ "$1" = "$2" ] && _ok || _no "evidence line" "want: $2
got:  $1
$OUTPUT"
}
lines() { printf '%s\n' "$@"; }

# ---------------------------------------------------------------------------
# The readings: every case counts, whatever its tags
# ---------------------------------------------------------------------------

t "full set: phase-tagged, grounding-tagged and untagged cases all count"
  mk_q "$Q_ON"; mk_l "$(lines "pass a phase" "pass b" "pass c grounding" "pass d phase grounding" "pass e")"
  run_en
  expect_exit 0
  expect_out "evals: 5 of 5 case(s) passed; grounding: 2 of 2"
  expect_line "$(oae)" "output-accuracy-evals | enforce | scripts/eval-run.sh | 1.0000 | 0.9 | pass"
  expect_line "$(grd)" "grounding | enforce | scripts/lib/eval-grounding.sh | 1.0000 | 0.9 | pass"

t "full set: a failing untagged case lowers the ratio, which a phase-only run would not see"
  mk_q "$Q_ON"; mk_l "$(lines "pass a phase" "pass b phase" "fail c" "fail d" "pass g grounding")"
  run_en
  expect_exit 1
  expect_line "$(oae)" "output-accuracy-evals | enforce | scripts/eval-run.sh | 0.6000 | 0.9 | fail"

t "ratio: floored to four places, never rounded up (2 of 3 is 0.6666)"
  mk_q "$Q_ON"; mk_l "$(lines "pass a" "pass b" "fail c")"
  run_en
  expect_line "$(oae)" "output-accuracy-evals | enforce | scripts/eval-run.sh | 0.6666 | 0.9 | fail"

t "ratio: exactly the threshold passes (9 of 10 against 0.9)"
  mk_q "$Q_ON"; mk_l "$(lines "pass c1" "pass c2" "pass c3" "pass c4" "pass c5" "pass c6" "pass c7" "pass c8" "pass c9" "fail c10")"
  run_en
  expect_line "$(oae)" "output-accuracy-evals | enforce | scripts/eval-run.sh | 0.9000 | 0.9 | pass"

t "grounding: its ratio is over the cases tagged exactly grounding"
  mk_q "$Q_ON"; mk_l "$(lines "pass a grounding" "fail b grounding" "pass c" "fail d grounding-ish")"
  run_en
  expect_line "$(grd)" "grounding | enforce | scripts/lib/eval-grounding.sh | 0.5000 | 0.9 | fail"
  expect_exit 1

t "grounding: no case tagged grounding is not covered, and the accuracy line still reads"
  mk_q "$Q_ON"; mk_l "$(lines "pass a" "pass b")"
  run_en
  expect_exit 2
  expect_out "grounding: no case tagged grounding"
  expect_line "$(oae)" "output-accuracy-evals | enforce | scripts/eval-run.sh | 1.0000 | 0.9 | pass"
  expect_out "grounding | enforce | scripts/lib/eval-grounding.sh | - | 0.9 | not covered — no case is tagged grounding"

t "a failed case is read even though the runner exits non-zero"
  mk_q "$Q_ON"; CMD='bash stub.sh; exit 1' mk_l "$(lines "pass a" "fail b" "pass g grounding")"
  run_en
  expect_exit 1
  expect_line "$(oae)" "output-accuracy-evals | enforce | scripts/eval-run.sh | 0.6666 | 0.9 | fail"

t "an advise dimension keeps its own mode on the line"
  mk_q '  - id: output-accuracy-evals
    mode: advise
    threshold: "0.5"
  - id: grounding
    mode: off'
  mk_l "$(lines "pass a" "fail b")"
  run_en
  expect_exit 0
  expect_line "$(oae)" "output-accuracy-evals | advise | scripts/eval-run.sh | 0.5000 | 0.5 | pass"
  expect_out "grounding | off | scripts/lib/eval-grounding.sh | - | 0.9 | not covered — off in quality.md"

t "every evidence line is in the shape readings-record.sh stores"
  mk_q "$Q_ON"; mk_l "$(lines "pass a grounding" "fail b")"
  run_en
  ok=1
  for l in "$(oae)" "$(grd)"; do readings_evidence_split "$l" || ok=0; done
  [ "$ok" = 1 ] && _ok || _no "a line is not in the shape of docs/quality-programme-design.md § Evidence lines" "$OUTPUT"

t "the command's own output is never printed whole"
  mk_q "$Q_ON"; mk_l "$(lines "pass a" "pass b grounding")"
  run_en
  expect_no_out "pass b grounding"

# ---------------------------------------------------------------------------
# Off, n/a: nothing runs
# ---------------------------------------------------------------------------

t "off by default: both lines read not covered, exit 0, and the command is not run"
  mk_q '  - id: flake-detection
    mode: off'
  CMD='touch ran.marker; cat cases.txt' mk_l "$(lines "pass a")"
  run_en
  expect_exit 0
  expect_line "$(oae)" "output-accuracy-evals | off | scripts/eval-run.sh | - | 0.9 | not covered — off by default"
  expect_line "$(grd)" "grounding | off | scripts/lib/eval-grounding.sh | - | 0.9 | not covered — off by default"
  [ ! -e "$L/ran.marker" ] && _ok || _no "the command ran with both dimensions off"

t "n/a: the line is skipped with the reason, and nothing runs"
  mk_q '  - id: output-accuracy-evals
    mode: "n/a — no model calls"
  - id: grounding
    mode: "n/a — no model calls"'
  mk_l "$(lines "pass a")"
  run_en
  expect_exit 0
  expect_line "$(oae)" "output-accuracy-evals | n/a | scripts/eval-run.sh | - | - | skipped — no model calls"

# ---------------------------------------------------------------------------
# Not covered, never a pass
# ---------------------------------------------------------------------------

t "no command declared (a placeholder) is not covered, on both lines"
  mk_q "$Q_ON"; CMD='[the command that runs the evals]' mk_l "$(lines "pass a")"
  run_en
  expect_exit 2
  expect_out "no eval command in .sparkle/profile.md"
  expect_out "output-accuracy-evals | enforce | scripts/eval-run.sh | - | 0.9 | not covered — no eval command"
  expect_out "grounding | enforce | scripts/lib/eval-grounding.sh | - | 0.9 | not covered — no eval command"

t "no profile.md is not covered"
  mk_q "$Q_ON"; mk_l "$(lines "pass a")"
  rm -f "$L/.sparkle/profile.md"
  run_en
  expect_exit 2
  expect_out "no .sparkle/profile.md"

t "two command lines are not covered"
  mk_q "$Q_ON"; CMD=$'bash stub.sh\nbash stub.sh' mk_l "$(lines "pass a")"
  run_en
  expect_exit 2
  expect_out "declares 2 command lines"

t "a line in another shape is not covered, naming the line"
  mk_q "$Q_ON"; mk_l "$(lines "pass a" "ok b")"
  run_en
  expect_exit 2
  expect_out "line 2 of the eval command's output is not a case line"

t "a case id twice is not covered"
  mk_q "$Q_ON"; mk_l "$(lines "pass a" "fail a")"
  run_en
  expect_exit 2
  expect_out "case a appears twice"

t "tokens= once on a line is read"
  mk_q "$Q_ON"; mk_l "$(lines "pass a tokens=1")"
  run_en
  expect_out "evals: 1 of 1 case(s) passed"

t "tokens= twice on a line is not covered, as in eval-run.sh"
  mk_q "$Q_ON"; mk_l "$(lines "pass a tokens=1 tokens=2")"
  run_en
  expect_exit 2
  expect_out "tokens= appears twice"

t "no case lines, and a non-zero exit, is not covered"
  mk_q "$Q_ON"; CMD='echo boom >&2; exit 3' mk_l ""
  run_en
  expect_exit 2
  expect_out "exited 3 and printed no case lines"

t "no case lines at all is not covered"
  mk_q "$Q_ON"; mk_l ""
  run_en
  expect_exit 2
  expect_out "printed no case lines"

t "a command that outlives --timeout is stopped and not covered"
  mk_q "$Q_ON"; CMD='sleep 30' mk_l ""
  run_en --timeout 1
  expect_exit 2
  expect_out "did not finish within 1s"

# ---------------------------------------------------------------------------
# The install (docs/quality-programme-design.md § One recorded install), as flake-scan.sh reads it
# ---------------------------------------------------------------------------

t "install: a failed install is not covered, and the command is not run"
  mk_q "$Q_ON"; CMD='touch ran.marker; cat cases.txt' mk_l "$(lines "pass a")"
  printf 'npm ci\ninstall: failed — exit 1\n' > "$TEST_TMP/inst.out"
  run_en --install "$TEST_TMP/inst.out"
  expect_exit 2
  expect_out "the recorded Install command did not succeed"
  [ ! -e "$L/ran.marker" ] && _ok || _no "the command ran after a failed install"

t "install: ok goes on and runs the command"
  mk_q "$Q_ON"; mk_l "$(lines "pass a")"
  printf 'install: ok\n' > "$TEST_TMP/inst.out"
  run_en --install "$TEST_TMP/inst.out"
  expect_line "$(oae)" "output-accuracy-evals | enforce | scripts/eval-run.sh | 1.0000 | 0.9 | pass"

t "install: none recorded goes on"
  mk_q "$Q_ON"; mk_l "$(lines "pass a")"
  printf 'install: none — no Install command is recorded\n' > "$TEST_TMP/inst.out"
  run_en --install "$TEST_TMP/inst.out"
  expect_line "$(oae)" "output-accuracy-evals | enforce | scripts/eval-run.sh | 1.0000 | 0.9 | pass"

t "install: a file with no result line is not covered"
  mk_q "$Q_ON"; mk_l "$(lines "pass a")"
  printf 'something else\n' > "$TEST_TMP/inst.out"
  run_en --install "$TEST_TMP/inst.out"
  expect_exit 2
  expect_out "no install result"

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: an override flag is refused"
  mk_q "$Q_ON"; mk_l "$(lines "pass a")"
  run_en --force
  expect_exit 2
  expect_out "there is no override"

t "usage: no repo is refused"
  run_cmd bash "$EN"
  expect_exit 2
  expect_out "usage: eval-nightly.sh"

t "usage: a --timeout that is not a whole number is refused"
  mk_q "$Q_ON"; mk_l "$(lines "pass a")"
  run_en --timeout 0
  expect_exit 2
  expect_out "--timeout takes a whole number"
