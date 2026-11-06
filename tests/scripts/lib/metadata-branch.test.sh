#!/usr/bin/env bash
# Tests for scripts/lib/metadata-branch.sh, the one reader of sparkle-config.md keys: the
# metadata branch's name (approved-graph.sh, quality-evidence.sh) and the context budgets
# (scout-graph-check.sh G8, scout-misses.sh). The callers' own tests cover what each does
# with the answer; this file pins the reader.

# shellcheck source=../../lib/assert.sh
. "$ASSERT"

LIB="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/lib/metadata-branch.sh"

# name_of <config-line> -- commits a sparkle-config.md holding the line; runs mb_name on HEAD.
name_of() {
  local r
  r=$(mk_repo mb)
  mkdir -p "$r/.sparkle"
  printf '%s\n' "$1" > "$r/.sparkle/sparkle-config.md"
  git -C "$r" add -A && git -C "$r" commit -qm cfg
  # shellcheck source=/dev/null
  OUTPUT=$(. "$LIB"; mb_name "$r" HEAD 2>&1)
  STATUS=$?
}

# count_of <config-text> -- mb_config_count context_budget_sonnet 400000 over the text.
count_of() {
  # shellcheck source=/dev/null
  OUTPUT=$(. "$LIB"; printf '%s\n' "$1" | mb_config_count context_budget_sonnet 400000 2>&1)
  STATUS=$?
}

# --- bug hunt 2026-11-06 (area C) ---------------------------------------------------------
# BUG-205: mb_name took the second awk field of `metadata_branch:` and refused a value with a
# quote, so `metadata_branch: "dev"` (legal YAML) read as no metadata branch, and every graph
# lookup through approved-graph.sh skipped it. It now reads the key with mb_config_key.

t "BUG-205: a quoted metadata_branch is read"
  name_of 'metadata_branch: "dev"            # canonical branch for project state'
  expect_exit 0
  expect_out "dev"
  expect_no_out '"'

t "BUG-205: a single-quoted metadata_branch is read"
  name_of "metadata_branch: 'team/dev'"
  expect_exit 0
  expect_out "team/dev"
  expect_no_out "'"

t "BUG-205 control: the template's unquoted spelling is read"
  name_of 'metadata_branch: dev            # canonical branch for project state'
  expect_exit 0
  expect_out "dev"

t "BUG-205 control: a value with a shell character is still refused"
  name_of 'metadata_branch: dev;rm'
  expect_exit 1

t "BUG-205 control: no metadata_branch key is no metadata branch"
  name_of 'pr_target: main'
  expect_exit 1

# BUG-202: the budget readers kept a value only when it was all digits and otherwise used the
# default without a word. mb_config_count reads it or refuses it.

t "BUG-202: 200,000, 200_000 and a quoted \"200000\" are all 200000"
  for v in '200,000' '200_000' '"200000"' "'200000'" '200000   # lowered'; do
    count_of "- **context_budget_sonnet**: $v"
    expect_exit 0
    expect_out "200000"
  done

t "BUG-202: a budget that is set but not a whole number is refused"
  count_of 'context_budget_sonnet: lots'
  expect_exit 1
  if [ -z "$OUTPUT" ]; then _ok; else _no "a refused budget printed something" "$OUTPUT"; fi

t "BUG-202: a budget of more than 15 digits is refused, not wrapped"
  count_of 'context_budget_sonnet: 1234567890123456789012'
  expect_exit 1

t "BUG-202 control: a plain budget is read, a leading zero as base 10"
  count_of 'context_budget_sonnet: 0250000'
  expect_exit 0
  expect_out "250000"

t "BUG-202 control: no budget line, or an empty one, is the default"
  count_of 'context_budget_opus: 100000'
  expect_exit 0
  expect_out "400000"
  count_of 'context_budget_sonnet:    # not set'
  expect_exit 0
  expect_out "400000"
