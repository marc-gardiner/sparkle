#!/usr/bin/env bash
# Tests for scripts/adversarial-guard.sh — the presence gate on the proof behind
# every test build-adversarial-verifier-agent keeps (ROADMAP.md Phase 61 bound).
#
# The properties pinned hardest, because each is a way the gate could look like it
# works while enforcing nothing:
#   1. An empty or missing log exits 2, never PASS — "wrote no log" and "attacked
#      nothing and proved it" must not look alike.
#   2. A `kept` block with `Variant run: pass` FAILS. That is the whole point: a
#      test that caught nothing has not earned its place.
#   3. `NO CANDIDATES:` is a pass ONLY with a reason attached.
#   4. A placeholder in any field FAILS (not-evasive) — padding a proof is not proving.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
AGUARD="${ADVERSARIAL_GUARD:-$ROOT/scripts/adversarial-guard.sh}"

run_guard() {
  OUTPUT=$(bash "$AGUARD" "$@" 2>&1)
  STATUS=$?
}

mk() {
  printf '%s\n' "$2" > "$TEST_TMP/$1"
  LOG="$TEST_TMP/$1"
}

KEPT_OK=$'CANDIDATE: rejects an expired token\nDisposition: kept\nClean run: pass\nVariant run: fail (mutant that removed the exp check at auth.ts:44)\nKept as: tests/auth.adversarial.test.ts'
DISCARDED_OK=$'CANDIDATE: tolerates an empty header\nDisposition: discarded\nClean run: pass\nVariant run: pass'

# --- usage / error paths (exit 2) -----------------------------------------

t "usage: no arguments exits 2"
  run_guard
  expect_exit 2
  expect_out "usage"

t "usage: a flag exits 2 — the gate has no override"
  run_guard --skip
  expect_exit 2
  expect_out "no override flags"

t "usage: a missing log exits 2 rather than being skipped"
  run_guard "$TEST_TMP/nope.md"
  expect_exit 2
  expect_out "not found"

t "an empty log exits 2 — not a pass"
  mk "empty.md" ""
  run_guard "$LOG"
  expect_exit 2
  expect_out "empty"

# --- candidates present ----------------------------------------------

t "a log with a kept and a discarded block passes"
  mk "ok.md" "$KEPT_OK"$'\n\n'"$DISCARDED_OK"
  run_guard "$LOG"
  expect_exit 0
  expect_out "PASS"

t "candidates: a log with no candidate blocks and no NO CANDIDATES line fails"
  mk "av1.md" $'nothing structured here\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "candidates"

t "NO CANDIDATES with a reason passes"
  mk "none.md" $'NO CANDIDATES: phase touched only markdown docs\n'
  run_guard "$LOG"
  expect_exit 0
  expect_out "PASS"

t "NO CANDIDATES with no reason fails"
  mk "none-bare.md" $'NO CANDIDATES:\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "candidates"

# --- disposition -----------------------------------------------------

t "disposition: a block with no Disposition fails"
  mk "av2.md" $'CANDIDATE: something\nClean run: pass\nVariant run: fail (a mutant)\nKept as: tests/x.test.ts\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "disposition"

# --- kept-clean / kept-variant / kept-path the kept-test proof --------------------------------

t "kept-variant: a kept block whose Variant run is pass fails — it caught nothing"
  mk "av4.md" $'CANDIDATE: weak test\nDisposition: kept\nClean run: pass\nVariant run: pass\nKept as: tests/x.test.ts\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "kept-variant"

t "kept-variant: a kept block whose Variant run: fail has no parenthetical fails"
  mk "av4b.md" $'CANDIDATE: unproven test\nDisposition: kept\nClean run: pass\nVariant run: fail\nKept as: tests/x.test.ts\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "kept-variant"

t "kept-clean: a kept block whose Clean run is fail fails"
  mk "av3.md" $'CANDIDATE: broken test\nDisposition: kept\nClean run: fail\nVariant run: fail (a mutant)\nKept as: tests/x.test.ts\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "kept-clean"

t "kept-path: a kept block with no Kept as path fails"
  mk "av5.md" $'CANDIDATE: homeless test\nDisposition: kept\nClean run: pass\nVariant run: fail (a mutant)\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "kept-path"

t "a discarded block needs no Kept as path"
  mk "disc.md" "$DISCARDED_OK"
  run_guard "$LOG"
  expect_exit 0

# --- not-evasive ---------------------------------------------------

t "not-evasive: a placeholder in a field fails"
  mk "av6.md" $'CANDIDATE: padded\nDisposition: kept\nClean run: pass\nVariant run: fail (TBD)\nKept as: tests/x.test.ts\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "not-evasive"

# --- Technique: (ROADMAP.md Phase 87 Wave 1a) ------------------------------
# An optional field naming which pass wrote the candidate. Absent means
# edge-case, so a log written before the field existed passes unchanged — every
# fixture above is one, and none of them was edited when it landed.

FI_KEPT=$'CANDIDATE: serves the cached rate when the rates API times out\nTechnique: fault-injection\nDisposition: kept\nClean run: pass\nVariant run: fail (removed the except TimeoutError branch at rates.py:31)\nKept as: tests/test_rates.py'

t "backward compat: a log with no Technique: lines passes, every block counted as edge-case"
  mk "old.md" "$KEPT_OK"$'\n\n'"$DISCARDED_OK"
  run_guard "$LOG"
  expect_exit 0
  expect_out "techniques: edge-case 2"$'\n'

t "a kept fault-injection candidate with its proof passes and is counted as one"
  mk "fi.md" "$FI_KEPT"$'\n\n'"$KEPT_OK"
  run_guard "$LOG"
  expect_exit 0
  expect_out "techniques: edge-case 1, fault-injection 1"

t "Technique: is read case-insensitively, like Disposition:"
  mk "fi-case.md" "${FI_KEPT/fault-injection/Fault-Injection}"
  run_guard "$LOG"
  expect_exit 0
  expect_out "techniques: fault-injection 1"

t "a fault-injection candidate that also passes the broken variant cannot be kept"
  mk "fi-weak.md" $'CANDIDATE: tolerates a timeout\nTechnique: fault-injection\nDisposition: kept\nClean run: pass\nVariant run: pass\nKept as: tests/test_rates.py\n'
  run_guard "$LOG"
  expect_exit 1
  expect_out "kept-variant"

t "control: the same candidate, discarded, passes"
  mk "fi-disc.md" $'CANDIDATE: tolerates a timeout\nTechnique: fault-injection\nDisposition: discarded\nClean run: pass\nVariant run: pass\n'
  run_guard "$LOG"
  expect_exit 0
  expect_out "techniques: fault-injection 1"

CT_KEPT=$'CANDIDATE: rejects a rates response with no currency field\nTechnique: contract\nDisposition: kept\nClean run: pass\nVariant run: fail (removed the required-field check at rates_client.py:18)\nKept as: tests/test_rates_client.py'

t "a kept contract candidate with its proof passes and is counted"
  mk "ct.md" "$CT_KEPT"$'\n\n'"$FI_KEPT"$'\n\n'"$KEPT_OK"
  run_guard "$LOG"
  expect_exit 0
  expect_out "techniques: edge-case 1, fault-injection 1, contract 1"

t "a contract candidate that also passes the broken variant cannot be kept"
  mk "ct-weak.md" "${CT_KEPT/fail (removed the required-field check at rates_client.py:18)/pass}"
  run_guard "$LOG"
  expect_exit 1
  expect_out "kept-variant"

# Characterization inverts the proof: the clean run passes at head
# and at the base ref (parity), and the variant is the pinned output changed by hand.
CH_KEPT=$'CANDIDATE: formats a rate to two places, as the base ref did\nTechnique: characterization\nDisposition: kept\nClean run: pass (at head and at the base ref)\nVariant run: fail (rounded the pinned rate to one place in format.py:12)\nKept as: tests/test_format.py'

t "a kept characterization candidate with its proof passes and is counted"
  mk "ch.md" "$CH_KEPT"$'\n\n'"$CT_KEPT"$'\n\n'"$FI_KEPT"$'\n\n'"$KEPT_OK"
  run_guard "$LOG"
  expect_exit 0
  expect_out "techniques: edge-case 1, fault-injection 1, contract 1, characterization 1"

t "a characterization candidate that cannot tell base from head behaviour cannot be kept"
  mk "ch-weak.md" "${CH_KEPT/fail (rounded the pinned rate to one place in format.py:12)/pass}"
  run_guard "$LOG"
  expect_exit 1
  expect_out "kept-variant"

t "disposition: a Technique outside the closed set fails"
  mk "tech-bad.md" "${FI_KEPT/fault-injection/chaos}"
  run_guard "$LOG"
  expect_exit 1
  expect_out "FAIL  disposition"
  expect_out "chaos"

t "not-evasive: a placeholder Technique fails"
  mk "tech-tbd.md" "${FI_KEPT/fault-injection/TBD}"
  run_guard "$LOG"
  expect_exit 1
  expect_out "not-evasive"

# --- Windows line endings --------------------------------------------------

t "a CRLF log is read the same as an LF one"
  printf 'CANDIDATE: expired token\r\nDisposition: kept\r\nClean run: pass\r\nVariant run: fail (a mutant)\r\nKept as: tests/x.test.ts\r\n' > "$TEST_TMP/crlf.md"
  run_guard "$TEST_TMP/crlf.md"
  expect_exit 0

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

t "BUG-70: a test NAMED for an unknown-input edge case is not a placeholder"
  mk "av70.md" $'CANDIDATE: rejects unknown currency code\nDisposition: kept\nClean run: pass\nVariant run: fail (killed the unknown-code branch)\nKept as: tests/currency.test.ts\n'
  run_guard "$TEST_TMP/av70.md"
  expect_exit 0
  expect_no_out "FAIL  not-evasive"

t "BUG-70: a kept path under a 'tk/' or 'na/' directory is not a placeholder"
  mk "av70b.md" $'CANDIDATE: widget renders\nDisposition: kept\nClean run: pass\nVariant run: fail (a mutant)\nKept as: src/tk/na/widget.test.py\n'
  run_guard "$TEST_TMP/av70b.md"
  expect_exit 0

t "BUG-70 control: a WHOLE-value placeholder still fails not-evasive"
  mk "av70c.md" $'CANDIDATE: padded\nDisposition: kept\nClean run: pass\nVariant run: fail (a mutant)\nKept as: N/A\n'
  run_guard "$TEST_TMP/av70c.md"
  expect_exit 1
  expect_out "not-evasive"

t "BUG-70 control: 'fail (unknown)' is still a placeholder kill description"
  mk "av70d.md" $'CANDIDATE: padded\nDisposition: kept\nClean run: pass\nVariant run: FAIL (Unknown)\nKept as: tests/x.test.ts\n'
  run_guard "$TEST_TMP/av70d.md"
  expect_exit 1
  expect_out "not-evasive"

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

# ---------------------------------------------------------------------------
# BUG-34  scripts/adversarial-guard.sh:87-137 — FIXED, kept as a regression test
#
# check_block() used to open with `[ -n "$name" ] || return 0`. `name` is
# whatever follows "CANDIDATE:" on the header line. A bare `CANDIDATE:` line
# (nothing, or only whitespace, after the colon) made `name` empty, so the
# entire block — Disposition, Clean run, Variant run, Kept as, the
# placeholder scan — was skipped. candidates's count (`grep -c '^CANDIDATE:'`) still
# included the block, so candidates passed too. A "kept" test whose clean run FAILED
# (should trip kept-clean), whose variant run PASSED — caught nothing (should trip
# kept-variant) — and with no `Kept as:` path (should trip kept-path) reported a clean PASS.
# ---------------------------------------------------------------------------

t "BUG-34: an unnamed CANDIDATE block with a failed clean-run proof still blocks"
  cat > "$TEST_TMP/av-unnamed.log" <<'EOF'
CANDIDATE:
Disposition: kept
Clean run: fail
Variant run: pass
Kept as:
EOF
  run_cmd bash "$ADVERSARIAL_GUARD" "$TEST_TMP/av-unnamed.log"
  expect_exit 1
  expect_out "kept-clean"

t "BUG-34 control: the identical block WITH a name is caught"
  cat > "$TEST_TMP/av-named.log" <<'EOF'
CANDIDATE: test_alpha_negative_amount
Disposition: kept
Clean run: fail
Variant run: pass
Kept as:
EOF
  run_cmd bash "$ADVERSARIAL_GUARD" "$TEST_TMP/av-named.log"
  expect_exit 1
  expect_out "kept-clean"

# --- bug hunt 2026-11-06 (area A: hooks and commit gates) ---------------------
#
# Each case below was red against the gate as it stood (a gated repro, run with
# SPARKLE_BUGHUNT=1), and turned green with its fix. Each header says what was
# wrong; each keeps a control beside it.

AVG="$AGUARD"

# ---------------------------------------------------------------------------
# BUG-111  scripts/adversarial-guard.sh:84-94 (candidates) vs :141-158 (not-evasive)
#
# not-evasive refuses a placeholder in any field of a candidate block, but the one line
# that lets the verifier skip every block -- `NO CANDIDATES: <reason>` -- is
# only checked for a non-blank reason. `NO CANDIDATES: n/a` and
# `NO CANDIDATES: TBD` PASS, so "attacked nothing, said nothing" passes the gate
# whose header says it must not look like "attacked nothing for a reason".
# ---------------------------------------------------------------------------

t "BUG-111: 'NO CANDIDATES: n/a' fails"
  f="$TEST_TMP/adv-na.log"; printf 'NO CANDIDATES: n/a\n' > "$f"
  run_cmd bash "$AVG" "$f"
  expect_exit 1

t "BUG-111: 'NO CANDIDATES: TBD' fails"
  f="$TEST_TMP/adv-tbd.log"; printf 'NO CANDIDATES: TBD\n' > "$f"
  run_cmd bash "$AVG" "$f"
  expect_exit 1

t "BUG-111 control: 'NO CANDIDATES: <a real reason>' passes"
  f="$TEST_TMP/adv-ok.log"; printf 'NO CANDIDATES: docs-only phase, no production code changed\n' > "$f"
  run_cmd bash "$AVG" "$f"
  expect_exit 0

# --- the failure log: scripts/sparkle-findings.sh reads what a failing run records ----------

t "a failing run appends its rule ids to the check-failure log, under the branch's task slug"
  R=$(mk_repo); git -C "$R" checkout -q -b feat/demo
  mkdir -p "$R/.sparkle/.test-logs"; printf 'no candidates here\n' > "$R/.sparkle/.test-logs/adversarial-p1.md"
  run_guard "$R/.sparkle/.test-logs/adversarial-p1.md"
  expect_exit 1
  run_cmd cat "$R/.git/sparkle-check-failures.log"
  expect_out "adversarial-guard	demo	candidates"

t "a passing run writes no check-failure log"
  R=$(mk_repo); git -C "$R" checkout -q -b feat/demo
  mkdir -p "$R/.sparkle/.test-logs"; printf '%s\n' "$KEPT_OK" > "$R/.sparkle/.test-logs/adversarial-p1.md"
  run_guard "$R/.sparkle/.test-logs/adversarial-p1.md"
  expect_exit 0
  [ ! -e "$R/.git/sparkle-check-failures.log" ] && _ok || _no "log" "a pass wrote sparkle-check-failures.log"
