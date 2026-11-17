#!/usr/bin/env bash
# Tests for scripts/scout-measure.sh (ROADMAP.md Phase 89 — Scout's script half).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

GUARD="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/scout-measure.sh"

# mk_project — a repo with one module, two callers, one test, and an unrelated file.
mk_project() {
  local r
  r=$(mk_repo)
  mkdir -p "$r/src/billing" "$r/tests"
  printf '%s\n' "export function invoice() {}" > "$r/src/invoice.ts"
  printf '%s\n' "import { invoice } from './invoice'" > "$r/src/checkout.ts"
  printf '%s\n' "import { invoice } from '../invoice'" > "$r/src/billing/report.ts"
  printf '%s\n' "import { invoice } from '../src/invoice'" > "$r/tests/invoice.test.ts"
  printf '%s\n' "nothing to see here" > "$r/src/unrelated.ts"
  printf '%s\n' "export * from './x'" > "$r/src/billing/index.ts"
  printf '%s\n' "import './billing'" > "$r/src/app.ts"
  git -C "$r" add -A && git -C "$r" commit -qm "project"
  printf '%s' "$r"
}

line_for() { printf '%s\n' "$OUTPUT" | awk -F '\t' -v f="$1" '$1 == f'; }

t "M1: counts callers and covering tests by name, excluding the file itself"
r=$(mk_project)
run_guard --root "$r" src/invoice.ts
expect_exit 0
t "M1: the row reads dependents 2, tests 1, exists"
case "$(line_for src/invoice.ts)" in
  "src/invoice.ts"$'\t'*$'\t2\t1\texists') _ok ;;
  *) _no "got: $(line_for src/invoice.ts)" ;;
esac

t "M2: tokens are ceil(bytes * 2 / 5)"
bytes=$(wc -c < "$r/src/invoice.ts" | tr -d '[:space:]')
want=$(( (bytes * 2 + 4) / 5 ))
run_guard --root "$r" src/invoice.ts
case "$(line_for src/invoice.ts)" in
  "src/invoice.ts"$'\t'"$want"$'\t'*) _ok ;;
  *) _no "expected $want tokens for $bytes bytes, got: $(line_for src/invoice.ts)" ;;
esac

t "M3: a file the task will create is 0 tokens and state new"
run_guard --root "$r" src/refund.ts
case "$(line_for src/refund.ts)" in
  "src/refund.ts"$'\t0\t'*$'\tnew') _ok ;;
  *) _no "got: $(line_for src/refund.ts)" ;;
esac

t "M4: a generic stem (index) is measured by its directory's name"
run_guard --root "$r" src/billing/index.ts
# 'billing' appears in src/app.ts; src/billing/report.ts mentions only invoice.
case "$(line_for src/billing/index.ts)" in
  "src/billing/index.ts"$'\t'*$'\t1\t0\texists') _ok ;;
  *) _no "got: $(line_for src/billing/index.ts)" ;;
esac

t "M5: the total counts a shared dependent once"
printf '%s\n' "import { invoice } from './invoice'; import { refund } from './refund'" > "$r/src/both.ts"
printf '%s\n' "export function refund() {}" > "$r/src/refund.ts"
git -C "$r" add -A && git -C "$r" commit -qm "refund"
run_guard --root "$r" src/invoice.ts src/refund.ts
# invoice: checkout, report, both = 3. refund: both = 1. Distinct: 3.
case "$(line_for total)" in
  "total"$'\t'*$'\t3\t1\t-') _ok ;;
  *) _no "got: $(line_for total)" ;;
esac

t "M6: a path with a space measures as one file"
mkdir -p "$r/my docs"
printf '%s\n' "hello" > "$r/my docs/guide.md"
git -C "$r" add -A && git -C "$r" commit -qm "spacey"
run_guard --root "$r" "my docs/guide.md"
case "$(line_for "my docs/guide.md")" in
  "my docs/guide.md"$'\t'*$'\texists') _ok ;;
  *) _no "got: $OUTPUT" ;;
esac

t "M7: no files is a usage error"
run_guard --root "$r"
expect_exit 2

t "M8: a root that is not a git repository is a usage error"
d=$(mktemp -d "$TEST_TMP/plain.XXXXXX")
run_guard --root "$d" a.txt
expect_exit 2

t "M9: an unknown flag is a usage error"
run_guard --root "$r" --estimate src/invoice.ts
expect_exit 2

# --- bug hunt 2026-11-06 (area C) ---------------------------------------------------------
# BUG-200: each path was tested with `[ -f ]`, so an existing directory measured as state
# "new" with 0 tokens, the gate copied the 0 into measured_tokens, and G9's floor was 0. A
# directory is now refused (exit 2): `files:` lists the files a task touches.

r200=$(mk_repo scout200)
mkdir -p "$r200/src/auth"
for i in $(seq 1 50); do printf 'export const x%s = 1;\n' "$i"; done > "$r200/src/auth/login.ts"
git -C "$r200" add -A && git -C "$r200" commit -qm "project"

t "BUG-200: an existing directory is refused, not measured as a new, empty file"
  run_guard --root "$r200" src/auth
  expect_exit 2
  expect_out "src/auth is a directory"
  expect_no_out "	new"

t "BUG-200 control: a file inside the directory measures its size"
  run_guard --root "$r200" src/auth/login.ts
  expect_exit 0
  expect_out "src/auth/login.ts	"
  expect_out "	exists"

t "BUG-200 control: a path that does not exist yet is new and 0"
  run_guard --root "$r200" src/auth/logout.ts
  expect_exit 0
  expect_out "src/auth/logout.ts	0	"
  expect_out "	new"

# BUG-442: a glob or an absolute path names real files, so measuring it as a new, 0-token file hid
# the task's real size from G10 and G9. It is refused (exit 2) instead; a leading ./ stays one file.
t "BUG-442: a glob in files is refused, not measured as a new, empty file"
  run_guard --root "$r200" 'src/auth/*.ts'
  expect_exit 2
  expect_out "not a plain path"
  expect_no_out "	new"

t "BUG-442: an absolute path to a real file is refused"
  run_guard --root "$r200" "$r200/src/auth/login.ts"
  expect_exit 2
  expect_out "not a plain path"

t "BUG-442: a drive-letter path is refused"
  run_guard --root "$r200" 'C:/work/src/auth/login.ts'
  expect_exit 2
  expect_out "not a plain path"

t "BUG-442 control: ./ in front of a path is the same file"
  run_guard --root "$r200" ./src/auth/login.ts
  expect_exit 0
  expect_out "src/auth/login.ts	"
  expect_out "	exists"

# Folder tests and docs. A golden test names a folder, so a new file in it is covered with no stem
# match; a markdown file that names a file does not depend on it (Phase 15 run, items 16 and 10).
rF=$(mk_repo scoutF)
mkdir -p "$rF/src/render" "$rF/tests/golden" "$rF/docs"
printf '%s
' "export const a = 1" > "$rF/src/render/alpha.ts"
printf '%s
' "// compares every file under src/render with its saved output" > "$rF/tests/golden/render.test.ts"
printf '%s
' "# docs mention beta here" > "$rF/docs/notes.md"
printf '%s
' "import './beta'" > "$rF/src/user.ts"
printf '%s
' "export const top = 1" > "$rF/top.ts"
printf '%s
' "// golden over src/renderer only" > "$rF/tests/golden/other.test.ts"
git -C "$rF" add -A && git -C "$rF" commit -qm "fixture"

t "F1: a new file under a folder a golden test names gets a non-zero test count"
run_guard --root "$rF" src/render/beta.ts
expect_exit 0
case "$(line_for src/render/beta.ts)" in
  "src/render/beta.ts"$'	0	'*$'	1	new') _ok ;;
  *) _no "got: $(line_for src/render/beta.ts)" ;;
esac

t "F1 twin: a test that names only a longer folder (src/renderer) does not count"
run_guard --root "$rF" src/render/beta.ts
expect_out "total	0	"
case "$(line_for total)" in
  *$'	1	-') _ok ;;
  *) _no "got: $(line_for total)" ;;
esac

t "F2: a markdown file that names the file is not a dependent; a source file is"
case "$(line_for src/render/beta.ts)" in
  "src/render/beta.ts"$'	0	1	'*) _ok ;;
  *) _no "got: $(line_for src/render/beta.ts)" ;;
esac

t "F3: a top-level file uses no folder rule"
run_guard --root "$rF" top.ts
case "$(line_for top.ts)" in
  "top.ts"$'	'*$'	0	0	exists') _ok ;;
  *) _no "got: $(line_for top.ts)" ;;
esac

# A very large file is flagged, not capped (context/scout.md § Approval). After the total, a `large` line
# names the file that is more than half the task's tokens, when the task lists two or more files.
rL=$(mk_repo scoutL)
mkdir -p "$rL/openapi" "$rL/src"
for i in $(seq 1 200); do printf '  /bookings/%s:\n    get: {}\n' "$i"; done > "$rL/openapi/api.yaml"
printf '%s\n' "export const route = 1" > "$rL/src/route.ts"
printf '%s\n' "export const other = 2" > "$rL/src/other.ts"
git -C "$rL" add -A && git -C "$rL" commit -qm "fixture"

t "L1: one file over half the task's tokens gets a large line naming it, its tokens and its share (listed first, so the largest is kept, not the last)"
run_guard --root "$rL" openapi/api.yaml src/route.ts
expect_exit 0
big=$(printf '%s\n' "$OUTPUT" | awk -F '\t' '$1 == "openapi/api.yaml" { print $2 }')
all=$(line_for total | cut -f2)
case "$(line_for large)" in
  "large"$'\t'"openapi/api.yaml"$'\t'"$big"$'\t'"$((big * 100 / all))%"$'\t-') _ok ;;
  *) _no "got: $(line_for large)" "$OUTPUT" ;;
esac

t "L1 twin: two files of the same size get no large line -- neither is over half"
run_guard --root "$rL" src/route.ts src/other.ts
expect_exit 0
expect_no_out "large"

t "L2: a one-file task gets no large line -- its measured tokens already are that file's size"
run_guard --root "$rL" openapi/api.yaml
expect_exit 0
expect_no_out "large"
