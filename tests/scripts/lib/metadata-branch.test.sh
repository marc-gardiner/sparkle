#!/usr/bin/env bash
# Tests for scripts/lib/metadata-branch.sh, the one reader of sparkle-config.md keys: the
# metadata branch's name (approved-graph.sh, quality-evidence.sh) and the context budgets
# (scout-graph-check.sh's `budget` check, scout-misses.sh). The callers' own tests cover what each does
# with the answer; this file pins the reader.

# shellcheck source=../../lib/assert.sh
. "$ASSERT"

LIB="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/lib/metadata-branch.sh"

# name_of <config-line> -- commits a sparkle-config.md holding the line on the repo's first
# branch, makes that branch origin/HEAD, and runs mb_name.
name_of() {
  local r
  r=$(mk_repo mb)
  mkdir -p "$r/.sparkle"
  printf '%s\n' "$1" > "$r/.sparkle/sparkle-config.md"
  git -C "$r" add -A && git -C "$r" commit -qm cfg
  set_origin_head "$r" "$(git -C "$r" symbolic-ref --short HEAD)"
  # shellcheck source=/dev/null
  OUTPUT=$(. "$LIB"; mb_name "$r" 2>&1)
  STATUS=$?
  NR="$r"
}

# why_of <repo> -- runs mb_why.
why_of() {
  # shellcheck source=/dev/null
  OUTPUT=$(. "$LIB"; mb_why "$1" 2>&1)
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

# --- origin/HEAD names the metadata branch: the name comes from origin/HEAD ------------------------------------------------
# mb_name read `metadata_branch:` from the commit under check, so a task commit could point it
# at a branch it wrote. It now reads origin/HEAD's config, and fails closed without one
# (docs/quality-programme-design.md § The metadata branch's name comes from origin/HEAD).

t "origin/HEAD names the metadata branch: the checked-out branch's own config does not name the metadata branch"
  name_of 'metadata_branch: main'
  git -C "$NR" checkout -qb feat/x
  printf 'metadata_branch: feat/x\n' > "$NR/.sparkle/sparkle-config.md"
  git -C "$NR" commit -qam repoint
  # shellcheck source=/dev/null
  OUTPUT=$(. "$LIB"; mb_name "$NR" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "main"
  expect_no_out "feat/x"

t "origin/HEAD names the metadata branch: no origin/HEAD is no name, and mb_why gives the fix"
  name_of 'metadata_branch: main'
  git -C "$NR" symbolic-ref --delete refs/remotes/origin/HEAD
  # shellcheck source=/dev/null
  OUTPUT=$(. "$LIB"; mb_name "$NR" 2>&1); STATUS=$?
  expect_exit 1
  if [ -z "$OUTPUT" ]; then _ok; else _no "mb_name printed something with no origin/HEAD" "$OUTPUT"; fi
  why_of "$NR"
  expect_out "origin/HEAD is not set"
  expect_out "git remote set-head origin --auto"

t "origin/HEAD names the metadata branch: origin/HEAD with no sparkle-config.md is no name"
  r=$(mk_repo mb)
  set_origin_head "$r" "$(git -C "$r" symbolic-ref --short HEAD)"
  # shellcheck source=/dev/null
  OUTPUT=$(. "$LIB"; mb_name "$r" 2>&1); STATUS=$?
  expect_exit 1
  why_of "$r"
  expect_out "has no .sparkle/sparkle-config.md"
  expect_out "git remote set-head origin --auto"

t "origin/HEAD names the metadata branch: no metadata_branch key on origin/HEAD is explained"
  name_of 'pr_target: main'
  why_of "$NR"
  expect_out "has no metadata_branch key"

t "origin/HEAD names the metadata branch, control: mb_why prints nothing when the name is found"
  name_of 'metadata_branch: main'
  why_of "$NR"
  if [ -z "$OUTPUT" ]; then _ok; else _no "mb_why printed something for a named branch" "$OUTPUT"; fi

t "origin/HEAD names the metadata branch: a remote-tracking origin/HEAD (a real clone's) is read the same way"
  r=$(mk_repo mb)
  mkdir -p "$r/.sparkle"
  printf 'metadata_branch: dev\n' > "$r/.sparkle/sparkle-config.md"
  git -C "$r" add -A && git -C "$r" commit -qm cfg
  git -C "$r" update-ref refs/remotes/origin/main HEAD
  git -C "$r" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
  printf 'metadata_branch: other\n' > "$r/.sparkle/sparkle-config.md"
  git -C "$r" commit -qam local
  # shellcheck source=/dev/null
  OUTPUT=$(. "$LIB"; mb_name "$r" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "dev"
  expect_no_out "other"

# --- origin/HEAD sets the budget: the context budget comes from origin/HEAD too ------------------------------------
# scout-graph-check.sh's `budget` check and scout-misses.sh read context_budget_<model> from the commit under
# check (or its working tree), so a task branch could raise its own budget. mb_budget reads
# origin/HEAD's config instead (docs/quality-programme-design.md § Scout's context budget comes from origin/HEAD).

# budget_in <repo> -- runs mb_budget for sonnet with default 400000, printing what it set.
budget_in() {
  # shellcheck source=/dev/null
  OUTPUT=$(. "$LIB"; mb_budget "$1" sonnet 400000; rc=$?
    printf 'budget=%s\nfrom=%s\nwhy=%s\n' "$MB_BUDGET" "$MB_BUDGET_FROM" "$MB_WHY"; exit "$rc")
  STATUS=$?
}

t "origin/HEAD sets the budget: the budget is origin/HEAD's, not the checked-out branch's"
  name_of 'context_budget_sonnet: 200000'
  git -C "$NR" checkout -qb feat/x
  printf 'context_budget_sonnet: 900000\n' > "$NR/.sparkle/sparkle-config.md"
  git -C "$NR" commit -qam raise
  budget_in "$NR"
  expect_exit 0
  expect_out "budget=200000"
  expect_out "from=read from origin/HEAD ("
  expect_no_out "900000"

t "origin/HEAD sets the budget: origin/HEAD with no sparkle-config.md is the default"
  r=$(mk_repo mb)
  set_origin_head "$r" "$(git -C "$r" symbolic-ref --short HEAD)"
  budget_in "$r"
  expect_exit 0
  expect_out "budget=400000"
  expect_out "has no .sparkle/sparkle-config.md"

t "origin/HEAD sets the budget: no origin remote and no origin/HEAD is the default, and says why"
  r=$(mk_repo mb)
  budget_in "$r"
  expect_exit 0
  expect_out "budget=400000"
  expect_out "there is no origin remote"

t "origin/HEAD sets the budget: an origin remote with no origin/HEAD is exit 2, with the fix"
  r=$(mk_repo mb)
  git -C "$r" remote add origin "https://example.invalid/project.git"
  budget_in "$r"
  expect_exit 2
  expect_out "budget="$'\n'
  expect_out "origin/HEAD is not set"
  expect_out "git remote set-head origin --auto"

t "origin/HEAD sets the budget: a malformed budget on origin/HEAD is exit 1, not the default"
  name_of 'context_budget_sonnet: lots'
  budget_in "$NR"
  expect_exit 1
  expect_out "in origin/HEAD's .sparkle/sparkle-config.md is set but is not a whole number"
  expect_no_out "budget=400000"

t "origin/HEAD sets the budget: a remote-tracking origin/HEAD (a real clone's) is read the same way"
  r=$(mk_repo mb)
  mkdir -p "$r/.sparkle"
  printf 'context_budget_sonnet: 250000\n' > "$r/.sparkle/sparkle-config.md"
  git -C "$r" add -A && git -C "$r" commit -qm cfg
  git -C "$r" update-ref refs/remotes/origin/main HEAD
  git -C "$r" symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
  printf 'context_budget_sonnet: 900000\n' > "$r/.sparkle/sparkle-config.md"
  git -C "$r" commit -qam local
  budget_in "$r"
  expect_exit 0
  expect_out "budget=250000"
