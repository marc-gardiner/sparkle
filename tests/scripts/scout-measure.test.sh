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
