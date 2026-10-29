#!/usr/bin/env bash
# Repro tests for scripts/reference-guard.sh, scripts/glossary-lint.sh,
# scripts/structure-scan.sh and scripts/pr-body-guard.sh. Found by the
# 2026-09-26 hunt, round 2 (ROADMAP.md Phase 85). BUG-43, 44, 47, 50 and 56 are
# fixed and their cases now run unconditionally. BUG-45, 46, 48 and 49 left with
# the workflow graph and ledger scripts (ROADMAP.md Phase 97).

. "$(dirname "$0")/gate.sh"

STRUCTURE_SCAN="$BUGHUNT_ROOT/scripts/structure-scan.sh"

# ---------------------------------------------------------------------------
# BUG-43  scripts/reference-guard.sh:159-165 (R1) vs :171-177 (R2) — FIXED,
#         kept as a regression test
#
# R2's loop calls `declared_missing "$ref"` before reporting a miss; R1's
# loop used to have no such call — it reported immediately whenever
# `resolves "$path"` failed. The identical DECLARED_MISSING target
# (`benchmark/baselines/hello-world-`) was exempted when cited in R2's
# backtick form but NOT when cited in R1's `${CLAUDE_PLUGIN_ROOT}/...` form —
# same path, same declared-missing status, opposite verdict purely from
# which of the two documented reference syntaxes was used. R1 now calls
# `declared_missing` too.
# ---------------------------------------------------------------------------

mk_refguard_fixture() { # mk_refguard_fixture <content> -> prints root
  local root
  root=$(mktemp -d "$TEST_TMP/refguard.XXXXXX")
  mkdir -p "$root/context"
  # The path BUG-44's fixtures cite must actually exist IN THE FIXTURE ROOT —
  # reference-guard.sh resolves against the root it's given, never the real
  # sparkle repo this test runs from.
  printf '# Entry Lane\n' > "$root/context/entry-lane.md"
  printf '%s' "$1" > "$root/context/probe.md"
  printf '%s' "$root"
}

# The real DECLARED_MISSING list is empty now the first benchmark baseline has
# landed (2026-10-28), so BUG-43's tests run a throwaway copy of the guard with the
# entry the bug was about injected.
guard_with_entry() {
  local copy="$TEST_TMP/guard-bug43.sh"
  sed 's#^DECLARED_MISSING="$#DECLARED_MISSING="\nbenchmark/baselines/hello-world-|test fixture entry#' "$REFERENCE_GUARD" > "$copy"
  printf '%s' "$copy"
}

t "BUG-43: a declared-missing path cited in \${CLAUDE_PLUGIN_ROOT} form is exempt, same as backtick form"
  root=$(mk_refguard_fixture 'See ${CLAUDE_PLUGIN_ROOT}/benchmark/baselines/hello-world-run1.json for the baseline.
')
  run_cmd bash "$(guard_with_entry)" "$root"
  expect_exit 0

t "BUG-43 control: the same declared-missing path in backtick (R2) form IS exempt"
  root=$(mk_refguard_fixture 'See `benchmark/baselines/hello-world-run1.json` for the baseline.
')
  run_cmd bash "$(guard_with_entry)" "$root"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-44  scripts/reference-guard.sh:162 — FIXED, kept as a regression test
#
# `path=${path%%[.,:;\`\)]}` is a bracket-expression suffix removal, which
# strips exactly ONE trailing character. The R1 grep charset
# (`[A-Za-z0-9._*/-]*`) includes '.', so a real reference immediately
# followed by an ellipsis in prose ("...see ${CLAUDE_PLUGIN_ROOT}/context/foo.md...")
# had all three dots captured as part of the match, and only one was
# stripped — leaving a path with two trailing dots that does not exist,
# even though the real file does. The strip now loops until nothing more
# comes off.
# ---------------------------------------------------------------------------

t "BUG-44: a real path immediately followed by an ellipsis still resolves"
  root=$(mk_refguard_fixture 'Read ${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md... then continue.
')
  run_cmd bash "$REFERENCE_GUARD" "$root"
  expect_exit 0

t "BUG-44 control: the same path followed by a single period resolves"
  root=$(mk_refguard_fixture 'Read ${CLAUDE_PLUGIN_ROOT}/context/entry-lane.md.
')
  run_cmd bash "$REFERENCE_GUARD" "$root"
  expect_exit 0

# ---------------------------------------------------------------------------
# BUG-47  scripts/glossary-lint.sh:283-320 — FIXED, kept as a regression test
#
# The per-token loop computes `best` (the RENAME/AMBIGUOUS finding to
# report) while walking each constituent word of a multi-word identifier. If
# ANY constituent word was individually exempt (a Bounded Contexts term), the
# loop used to set `exempt_word=1` and break, and the whole-token `continue`
# discarded `best` — even when `best` was populated from a DIFFERENT,
# unrelated word earlier in the same identifier. `usrClient` (usr = known-bad
# variant of User, Client = an unrelated exempt Bounded Contexts term) stopped
# being flagged the moment `Client` was declared exempt, even though nothing
# about `Client` excuses `usr`. An exempt word is now excluded from candidacy
# only, not treated as excusing the whole token.
# ---------------------------------------------------------------------------

mk_glossary_exempt_fixture() { # <bounded-contexts-row-or-empty> -> prints glossary path
  local out; out=$(mktemp "$TEST_TMP/glossary.XXXXXX.md")
  cat > "$out" <<EOF
# C4 — Ubiquitous Language Glossary

## Generated By

- **Status**: COMPLETE

## Summary

| Metric | Value |
|--------|------:|
| Total raw terms observed | 4 |

## Canonical Terms

### Entities

| Canonical | Variants (component coverage) | Frequency | Definition source |
|---|---|---|---|
| \`User\` | \`User\` (auth), \`Usr\` (billing) | 20 | [x](x) |

### Actions

| Canonical | Variants (component coverage) | Frequency | Definition source |
|---|---|---|---|

## Ambiguities Requiring Review

_None._

## Bounded Contexts

| Surface form | Component | Definition | Distinct from |
|---|---|---|---|
$1

## Local Implementation Identifiers

| Identifier | Component | Definition |
|---|---|---|
EOF
  printf '%s' "$out"
}

t "BUG-47: 'usrClient' is still flagged RENAME once 'Client' is a Bounded Contexts term"
  glossary=$(mk_glossary_exempt_fixture '| `Client` | `billing-service` | The billing-side term for a customer | `support-service` |')
  changed=$(mktemp "$TEST_TMP/changed.XXXXXX.py")
  printf 'usrClient = load_usr_client()\n' > "$changed"
  run_cmd bash "$GLOSSARY_LINT" "$glossary" "$changed"
  expect_exit 1
  expect_out "GLOSSARY LINT FINDINGS"

t "BUG-47 control: the identical identifier with no Bounded Contexts exemption IS flagged"
  glossary=$(mk_glossary_exempt_fixture '')
  changed=$(mktemp "$TEST_TMP/changed2.XXXXXX.py")
  printf 'usrClient = load_usr_client()\n' > "$changed"
  run_cmd bash "$GLOSSARY_LINT" "$glossary" "$changed"
  expect_exit 1
  expect_out "GLOSSARY LINT FINDINGS"

# ---------------------------------------------------------------------------
# BUG-50  scripts/structure-scan.sh:52 (validator) and :146 (arithmetic use)
#         — FIXED, kept as a regression test
#
# `--source-line-limit` is validated with `*[!0-9]*` (all-digits), which
# accepts a leading zero. `LIMIT` is used unquoted inside a bash arithmetic
# context (`$(( (LIMIT * 9 + 4) / 5 ))`), and bash's arithmetic evaluator
# reads a leading-zero numeral as OCTAL. `--source-line-limit 050` used to
# silently measure the "huge" threshold against decimal 40, not the 50 the
# caller wrote, misclassifying a file the caller's real limit would not
# consider huge at all. `LIMIT` is now forced to base 10 (`$((10#$2))`) at
# assignment.
# ---------------------------------------------------------------------------

mk_line_count_repo() { # <n> -> prints repo path with one <n>-line source file
  local d n="$1"
  d=$(mktemp -d "$TEST_TMP/octal.XXXXXX")
  mkdir -p "$d/src"
  for i in $(seq "$n"); do echo "x = $i"; done > "$d/src/mid.py"
  {
    git -C "$d" init -q -b main
    git -C "$d" config user.email "test@example.invalid"
    git -C "$d" config user.name "Sparkle Test"
    git -C "$d" add -A
    git -C "$d" commit -qm baseline
  } >/dev/null 2>&1
  printf '%s' "$d"
}

t "BUG-50: '--source-line-limit 050' measures against 50, not octal 40"
  repo=$(mk_line_count_repo 80)
  run_cmd bash "$STRUCTURE_SCAN" "$repo" --source-line-limit 050
  expect_out "HUGE_FILES=0"

t "BUG-50 control: '--source-line-limit 50' (no leading zero) measures correctly"
  repo=$(mk_line_count_repo 80)
  run_cmd bash "$STRUCTURE_SCAN" "$repo" --source-line-limit 50
  expect_out "HUGE_FILES=0"

# ---------------------------------------------------------------------------
# BUG-56  scripts/pr-body-guard.sh:194-200 (B3) — FIXED, kept as a regression test
#
# B3's "breaking change carries a version bump" check used to scan every
# `*.json` file touched by the diff for any ADDED line containing the
# substring `"version"` — it never checked that `.claude-plugin/plugin.json`'s
# OWN `version` field changed, which is what CLAUDE.md's "Updating the
# Plugin" section actually requires. A PR that bumped an unrelated JSON
# file's own `"version"` key (a package-lock.json dependency, a fixture)
# satisfied B3 without the plugin's real version stamp ever moving. B3 is now
# scoped to `.claude-plugin/plugin.json` specifically.
# ---------------------------------------------------------------------------

mk_b3_fixture() { # -> prints repo path, two commits: baseline, then a "breaking"
                  # change to app.py plus an unrelated package-lock.json version bump
  local d
  d=$(mktemp -d "$TEST_TMP/b3.XXXXXX")
  {
    git -C "$d" init -q -b main
    git -C "$d" config user.email "test@example.invalid"
    git -C "$d" config user.name "Sparkle Test"
    git -C "$d" config commit.gpgsign false
    mkdir -p "$d/.claude-plugin"
    printf '{"name":"demo","version":"1.0.0"}\n' > "$d/.claude-plugin/plugin.json"
    printf '{"dependencies":{"foo":{"version":"1.0.0"}}}\n' > "$d/package-lock.json"
    git -C "$d" add -A
    git -C "$d" commit -qm baseline
    printf 'def f(): pass\n' > "$d/app.py"
    printf '{"dependencies":{"foo":{"version":"1.0.1"}}}\n' > "$d/package-lock.json"
    git -C "$d" add -A
    git -C "$d" commit -qm "breaking change to app.py"
  } >/dev/null 2>&1
  printf '%s' "$d"
}

run_pr_guard_in() { # run_pr_guard_in <repo> <body-file> <base-ref> — sets STATUS/OUTPUT
  local repo="$1" body="$2" base="$3" out status
  out=$(cd "$repo" && bash "$PR_GUARD" "$body" "$base" 2>&1)
  status=$?
  OUTPUT="$out"; STATUS=$status
}

t "BUG-56: an unrelated package-lock.json version bump does not satisfy B3"
  repo=$(mk_b3_fixture)
  body=$(mktemp "$TEST_TMP/b3-body.XXXXXX.md")
  printf '## Intent\nreal intent\n\n## Story\n**Breaking**: existing callers of f() must update.\n\n## Verification\nran the suite\n' > "$body"
  plugin_diff=$(git -C "$repo" diff main~1...HEAD -- .claude-plugin/plugin.json)
  if [ -n "$plugin_diff" ]; then
    OUTPUT="fixture no longer reproduces: plugin.json itself changed: $plugin_diff"
    STATUS=1
  else
    run_pr_guard_in "$repo" "$body" main~1
  fi
  # B3 now names plugin.json specifically, not any *.json's "version" key.
  expect_exit 1
  expect_out "B3"

t "BUG-56 control: a breaking change with NO version bump anywhere is still caught"
  repo=$(mk_b3_fixture)
  # Undo the package-lock.json bump so nothing in the diff carries a version bump.
  git -C "$repo" show HEAD~1:package-lock.json > "$repo/package-lock.json"
  git -C "$repo" -c user.email=test@example.invalid -c user.name=t commit -qam "revert the version bump"
  body=$(mktemp "$TEST_TMP/b3-body-control.XXXXXX.md")
  printf '## Intent\nreal intent\n\n## Story\n**Breaking**: existing callers of f() must update.\n\n## Verification\nran the suite\n' > "$body"
  run_pr_guard_in "$repo" "$body" main~2
  expect_exit 1
  expect_out "B3"
