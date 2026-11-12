#!/usr/bin/env bash
# Tests for scripts/testability-scan.sh, testability's reading: how many of a phase's changed
# source files no test file names. A test names a file when it contains the file's name stem as
# a whole word (scripts/lib/stem-match.sh, the rule scripts/scout-measure.sh counts tests with).
# Which files are source and which are tests is scripts/lib/source-files.sh, structure-scan's rule.
#
# Each case builds a small git repo, so the scan runs against real tracked and untracked files.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

SCAN_SH=$(cd "$(dirname "$0")/../.." && pwd)/scripts/testability-scan.sh

run_scan() { run_cmd bash "$SCAN_SH" "$@"; }

# mk_proj -- a committed repo: src/billing.ts with tests/billing.test.ts naming it, src/orphan.ts
# with no test, and a README. Sets PR.
mk_proj() {
  PR=$(mk_repo ts)
  mkdir -p "$PR/src" "$PR/tests"
  printf 'export const billing = 1;\n' > "$PR/src/billing.ts"
  printf 'export const orphan = 1;\n' > "$PR/src/orphan.ts"
  printf 'import { billing } from "../src/billing";\ntest("b", () => billing);\n' > "$PR/tests/billing.test.ts"
  printf '# readme\n' > "$PR/README.md"
  git -C "$PR" add -A && git -C "$PR" commit -qm "project"
}

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: no arguments exits 2"
  run_scan
  expect_exit 2
  expect_out "usage"

t "usage: a non-git path exits 2"
  run_scan "$TEST_TMP"
  expect_exit 2
  expect_out "not a git worktree"

t "usage: an unknown flag exits 2"
  mk_proj
  run_scan "$PR" --wat
  expect_exit 2
  expect_out "unknown flag"

# ---------------------------------------------------------------------------
# The reading
# ---------------------------------------------------------------------------

t "a changed source file that a test names has a test; one no test names does not (exit 1)"
  mk_proj
  run_scan "$PR" -- src/billing.ts src/orphan.ts
  expect_exit 1
  expect_out "FILES_MEASURED=2"
  expect_out "UNTESTED_FILES=1"
  expect_out "FILE=src/billing.ts tests:1"
  expect_out "FILE=src/orphan.ts tests:0"

t "every changed source file has a test: count 0, exit 0"
  mk_proj
  run_scan "$PR" -- src/billing.ts
  expect_exit 0
  expect_out "UNTESTED_FILES=0"

t "the test a phase has just written, not committed yet, counts"
  mk_proj
  printf 'import "../src/orphan";\n' > "$PR/tests/orphan.test.ts"
  run_scan "$PR" -- src/orphan.ts tests/orphan.test.ts
  expect_exit 0
  expect_out "FILES_MEASURED=1"
  expect_out "FILE=src/orphan.ts tests:1"

t "a name inside a longer word is not a test: the match is a whole word"
  mk_proj
  printf 'test("x", () => orphans);\n' > "$PR/tests/other.test.ts"
  git -C "$PR" add -A && git -C "$PR" commit -qm "other"
  run_scan "$PR" -- src/orphan.ts
  expect_exit 1
  expect_out "FILE=src/orphan.ts tests:0"

t "a file that mentions the name but is not a test file is not a test"
  mk_proj
  printf 'import { orphan } from "./orphan";\n' > "$PR/src/user.ts"
  git -C "$PR" add -A && git -C "$PR" commit -qm "user"
  run_scan "$PR" -- src/orphan.ts
  expect_exit 1
  expect_out "UNTESTED_FILES=1"

t "a test file, a doc and a deleted file are not measured"
  mk_proj
  git -C "$PR" rm -q src/orphan.ts
  run_scan "$PR" -- tests/billing.test.ts README.md src/orphan.ts
  expect_exit 0
  expect_out "FILES_MEASURED=0"
  expect_out "UNTESTED_FILES=0"

t "an index file is named by its directory, as scout-measure names it"
  mk_proj
  mkdir -p "$PR/src/invoices"
  printf 'export {};\n' > "$PR/src/invoices/index.ts"
  printf 'import "../src/invoices";\n' > "$PR/tests/invoices.test.ts"
  git -C "$PR" add -A && git -C "$PR" commit -qm "invoices"
  run_scan "$PR" -- src/invoices/index.ts
  expect_exit 0
  expect_out "FILE=src/invoices/index.ts tests:1"

t "a path with a space is written percent-encoded, one token"
  mk_proj
  printf 'x\n' > "$PR/src/my file.ts"
  run_scan "$PR" -- "src/my file.ts"
  expect_out "FILE=src/my%20file.ts tests:0"

t "the count agrees with scripts/scout-measure.sh's tests column for the same file"
  mk_proj
  M=$(cd "$PR" && bash "$(dirname "$SCAN_SH")/scout-measure.sh" src/billing.ts | awk -F'\t' '$1=="src/billing.ts"{print $4}')
  run_scan "$PR" -- src/billing.ts
  expect_out "FILE=src/billing.ts tests:$M"

# ---------------------------------------------------------------------------
# The evidence line (scripts/quality-evidence.sh reads this count)
# ---------------------------------------------------------------------------

t "the registry names the script as testability's checker, with a count unit and threshold 0"
  REG=$(cd "$(dirname "$SCAN_SH")/.." && pwd)/context/quality-registry.yaml
  OUTPUT=$(awk '/^  - id: testability$/{f=1;next} f&&/^  - id:/{exit} f' "$REG"); STATUS=0
  expect_out "checker: [scripts/testability-scan.sh]"
  expect_out "unit: count"
  expect_out 'threshold: "0"'
  expect_out "direction: lower"
