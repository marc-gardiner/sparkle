#!/usr/bin/env bash
# Repro cases from wave 3 of the 2026-11-13 bug hunt: the quality topology's parser and the
# readings Step 7 keeps for Step 10. Not fixed yet. Gated by bug_gate (tests/bug-hunt/gate.sh).
# Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh tests/bug-hunt/wave3

. "$(dirname "$0")/gate.sh"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
TOPO="$ROOT/scripts/quality-topology-check.sh"
DC="$ROOT/scripts/diff-coverage.sh"

# mk_qfile <body> -- Q, a quality.md whose ```yaml block holds <body> verbatim.
mk_qfile() {
  Q=$(mktemp "$TEST_TMP/q.XXXXXX")
  printf '# Quality\n\n```yaml\n%s\n```\n' "$1" > "$Q"
}

# ---------------------------------------------------------------------------------------------
# Control (runs always): a two-space list item with an unknown id fails QT3.
# ---------------------------------------------------------------------------------------------
t "control: '  - id: totally-bogus' fails QT3"
  mk_qfile $'dimensions:\n  - id: totally-bogus\n    mode: enforce'
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
t "control: '  - id: totally-bogus' is named in the failure"
  expect_out "unknown id 'totally-bogus'"

# ---------------------------------------------------------------------------------------------
# BUG-340  scripts/lib/quality-registry-parse.awk, the rule `/^[^[:space:]]/ { in_list = 0; next }`
#
# YAML lets a block sequence sit at the same indent as its key (`dimensions:` then `- id: x` at
# column 0). The parser reads any column-0 line as "the next top-level key", so the list ends at
# its first item, every entry is dropped, and NOLIST is not printed (the key was seen). The check
# prints `ok    0 entries` and VERDICT: PASS, an unknown id included; every reader through
# --effective then applies the registry defaults, so the file's `mode: off` (or a raised enforce)
# never takes effect.
# ---------------------------------------------------------------------------------------------
t "BUG-340: a column-0 list item is read, so an unknown id in it fails QT3"
  if bug_gate "BUG-340"; then
    mk_qfile $'dimensions:\n- id: totally-bogus\n  mode: enforce'
    run_cmd bash "$TOPO" "$Q"
    expect_exit 1
  fi
t "BUG-340: a column-0 list item is never silently dropped (no 'ok    0 entries')"
  if bug_gate "BUG-340"; then
    mk_qfile $'dimensions:\n- id: observability\n  mode: advise'
    run_cmd bash "$TOPO" "$Q"
    expect_no_out "0 entries"
  fi
t "BUG-340: --effective never applies the registry default to a dimension the file names"
  if bug_gate "BUG-340"; then
    mk_qfile $'dimensions:\n- id: observability\n  mode: advise'
    run_cmd bash "$TOPO" --effective "$Q"
    # Either the column-0 list is read (observability is advise, named) or it is refused (exit 1);
    # what may not happen is the default `enforce ... default` row.
    expect_no_out "observability	enforce	default"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-341  scripts/diff-coverage.sh --kept (lines 71-78): the kept reading is tied to HEAD only
#
# --run keeps its reading under `head: <HEAD>`, and --kept prints it while HEAD has not moved.
# Inside a phase HEAD never moves (the phase commit is the last step), so code changed after
# Step 7 (an 8b DEFECT_FOUND fix, then 8a passing, re-runs no Step 7:
# context/build-steps/step8b-adversarial-verification.md line 75, step8a line 117) still gets
# Step 7's reading at Step 10. Here: one changed line, covered, is kept as 1.0000; eight more
# lines are then added and never run, and --kept still says 1.0000 (1 of 1).
# ---------------------------------------------------------------------------------------------
dc_setup() {
  R=$(mk_repo)
  printf 'a = 1\nb = 2\n' > "$R/a.py"
  git -C "$R" add -A && git -C "$R" commit -qm base
  printf 'a = 10\nb = 2\n' > "$R/a.py"
  OUTPUT=$(cd "$R" && bash "$DC" --run "printf 'SF:a.py\nDA:1,1\nDA:2,1\nend_of_record\n' > cov.info" --report cov.info . 2>&1); STATUS=$?
}

t "control: --kept prints the reading --run kept when nothing changed since"
  dc_setup
  OUTPUT=$(bash "$DC" --kept "$R" 2>&1); STATUS=$?
  expect_out "coverage: 1 (1 of 1 changed"

t "BUG-341: --kept gives no reading for code changed after the --run"
  if bug_gate "BUG-341"; then
    dc_setup
    printf 'c = 3\nd = 4\ne = 5\nf = 6\ng = 7\nh = 8\ni = 9\nj = 10\n' >> "$R/a.py"
    OUTPUT=$(bash "$DC" --kept "$R" 2>&1); STATUS=$?
    expect_out "coverage: not covered"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-342  scripts/eval-run.sh --read (lines 220-222)   BUG-343  scripts/latency-apdex.sh --read
# (the `rec_head != HEAD_ID` test, about line 196)
#
# The same shape as BUG-341: Step 7 keeps the run under `head: <HEAD>`, and Step 10's --read
# recomputes the reading from it while HEAD has not moved, whatever changed on disk since.
# ---------------------------------------------------------------------------------------------
EVAL="$ROOT/scripts/eval-run.sh"
APDEX="$ROOT/scripts/latency-apdex.sh"
# kept_setup -- R, a repo whose task declares an LLM and a REST surface, whose profile declares a
# passing eval case and a 100 ms latency sample, with a.py changed; then each Step 7 run.
kept_setup() {
  R=$(mk_repo)
  printf 'x = 1\n' > "$R/a.py"
  git -C "$R" add -A && git -C "$R" commit -qm base
  mkdir -p "$R/.sparkle/tasks"
  printf '# t1\n\nLLM Integration: Yes\nREST API: Yes\n' > "$R/.sparkle/tasks/t1.md"
  printf '# Project profile\n\n## Commands\n### Evals\n```bash\necho pass c1\n```\n### Latency\n```bash\necho 100\n```\n' > "$R/.sparkle/profile.md"
  KQ=$(mktemp "$TEST_TMP/q.XXXXXX")
  printf '# Quality\n\n```yaml\ndimensions:\n  - id: output-accuracy-evals\n    mode: advise\n  - id: latency\n    mode: advise\n    cadence: per-phase\n```\n' > "$KQ"
  printf 'x = 2\n' > "$R/a.py"
  (cd "$R" && bash "$EVAL" --quality "$KQ" --task .sparkle/tasks/t1.md . > /dev/null 2>&1)
  (cd "$R" && bash "$APDEX" --quality "$KQ" --task .sparkle/tasks/t1.md . > /dev/null 2>&1)
}
read_evals() { OUTPUT=$(cd "$R" && bash "$EVAL" --read output-accuracy-evals --quality "$KQ" --task .sparkle/tasks/t1.md . 2>&1); STATUS=$?; }
read_apdex() { OUTPUT=$(cd "$R" && bash "$APDEX" --read --quality "$KQ" --task .sparkle/tasks/t1.md . 2>&1); STATUS=$?; }

t "control: eval-run --read recomputes the kept run when nothing changed since"
  kept_setup
  read_evals
  expect_out "evals: 1.0000 — 1 of 1 case(s) passed"
t "control: latency-apdex --read recomputes the kept run when nothing changed since"
  read_apdex
  expect_out "latency: 1.00 ["

t "BUG-342: eval-run --read gives no reading for code changed after the Step 7 run"
  if bug_gate "BUG-342"; then
    kept_setup
    printf 'y = 3\n' >> "$R/a.py"
    read_evals
    expect_out "evals: not covered"
  fi
t "BUG-343: latency-apdex --read gives no reading for code changed after the Step 7 run"
  if bug_gate "BUG-343"; then
    kept_setup
    printf 'y = 3\n' >> "$R/a.py"
    read_apdex
    expect_out "latency: not covered"
  fi
