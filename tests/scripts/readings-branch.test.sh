#!/usr/bin/env bash
# Tests for scheduled readings once they are recorded (ROADMAP.md Phase 87 Wave 3b item 1b;
# docs/quality-programme-design.md § Scheduled readings get a home): scripts/quality-profile.sh reading the sparkle-readings
# branch against --as-of, the `scheduled` check narrowed in scripts/quality-topology-check.sh, the scheduled
# workflow scripts/quality-ci.sh writes and checks (the `files` check, the `verdict` check, the `pin` check, the `scheduled` check), and the registry's
# stale_after block (scripts/quality-registry-check.sh's stale check). The record step has its own file,
# tests/scripts/readings-record.test.sh; this one uses it to put readings on a real bare origin.
#
# Every case runs against the REAL registry and taxonomy: supply-chain (nightly, checker
# scripts/dependency-audit.sh, family protects-people-and-data) and tech-debt-freshness
# (nightly) are facts about the shipped registry. Each rule has a control beside it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
QP="$REPO_ROOT/scripts/quality-profile.sh"
REC="$REPO_ROOT/scripts/readings-record.sh"
TOPO="$REPO_ROOT/scripts/quality-topology-check.sh"
CI_SH="$REPO_ROOT/scripts/quality-ci.sh"
TAB=$'\t'
NIGHTLY=".github/workflows/sparkle-quality-nightly.yml"
WEEKLY=".github/workflows/sparkle-quality-weekly.yml"
PERPR=".github/workflows/sparkle-quality-per-pr.yml"
VERSION=$(sed -n 's/^[[:space:]]*"version":[[:space:]]*"\([^"]*\)".*/\1/p' "$REPO_ROOT/.claude-plugin/plugin.json" | head -1)

if command -v sha256sum >/dev/null 2>&1; then sha() { sha256sum | cut -d' ' -f1; }
else sha() { shasum -a 256 | cut -d' ' -f1; }; fi

# new_proj <quality.md entries> -- a project on main with that quality.md and a sparkle-config
# naming main, committed and pushed to a bare origin; sets P and O.
new_proj() {
  P=$(mk_repo proj)
  git -C "$P" branch -qM main
  mkdir -p "$P/.sparkle"
  printf '# Sparkle config\n\n```yaml\nmetadata_branch: main\n```\n' > "$P/.sparkle/sparkle-config.md"
  printf '# Quality\n\n```yaml\ndimensions:\n%s\n```\n' "$1" > "$P/.sparkle/quality.md"
  write_commands_profile "$P" true
  git -C "$P" add -A && git -C "$P" commit -qm "quality.md"
  O=$(mktemp -d "$TEST_TMP/origin.XXXXXX")
  git init -q --bare "$O"
  git -C "$P" remote add origin "$O"
  git -C "$P" push -q origin main
}

# record <date> <run> <evidence line> -- a scheduled run's record step, then a fetch, as the
# verdict job's full-history checkout has it.
record() {
  local id="${3%% | *}" f
  f=$(mktemp "$TEST_TMP/out.XXXXXX"); printf '%s\n' "$3" > "$f"
  (cd "$P" && bash "$REC" --date "$1" --run "$2" --from "$f" "$id" > /dev/null 2>&1)
  git -C "$P" fetch -q origin
}

# qp <args>... -- the profile, from the project root.
qp() { OUTPUT=$(cd "$P" && bash "$QP" --ref main "$@" 2>&1); STATUS=$?; }
in_proj() { OUTPUT=$(cd "$P" && "$@" 2>&1); STATUS=$?; }

expect_row() {
  local line
  while IFS= read -r line; do case "$line" in "$1"*) _ok; return ;; esac; done <<< "$OUTPUT"
  _no "expected a row starting with: $(printf '%s' "$1" | tr '\t' '>')" "$OUTPUT"
}

# rehash <file> -- recompute body-sha256 after a case edits the body, to reach the rule behind the `edited` check.
rehash() {
  local f="$1" n body
  n=$(grep -n '^# body-sha256: ' "$f" | head -1 | cut -d: -f1)
  body=$(sed -n "$((n + 1)),\$p" "$f" | tr -d '\r' | sha)
  sed -i "${n}s/.*/# body-sha256: $body/" "$f"
}

SC_ADV='  - id: supply-chain
    mode: advise
  - id: tech-debt-freshness
    mode: advise
    cadence: weekly'
SC_ENF='  - id: supply-chain
    mode: enforce'
DIM="dimension${TAB}protects-people-and-data${TAB}supply-chain${TAB}"
TDIM="dimension${TAB}easy-to-change${TAB}tech-debt-freshness${TAB}"

# ---------------------------------------------------------------------------
# The profile: --as-of
# ---------------------------------------------------------------------------

t "as-of: a chosen nightly dimension and no --as-of is an error, never a clock"
  new_proj "$SC_ADV"
  qp --rows
  expect_exit 2
  expect_out "--as-of <YYYY-MM-DD> is needed"
  expect_out "never reads a clock"

t "as-of control: with no scheduled dimension chosen, no --as-of is needed"
  r=$(mk_repo plain)
  OUTPUT=$(cd "$r" && bash "$QP" --ref HEAD --rows 2>&1); STATUS=$?
  expect_exit 0

t "as-of: a date that is not real is refused"
  qp --rows --as-of 2026-13-01
  expect_exit 2
  expect_out "is not a real date"

t "branch: no sparkle-readings branch reads hollow, saying so"
  qp --rows --as-of 2026-11-07
  expect_exit 0
  expect_row "${DIM}advise${TAB}hollow${TAB}-${TAB}-${TAB}0${TAB}advise${TAB}-${TAB}no sparkle-readings branch"

# Readings: supply-chain passed on 2026-11-05 (run r1); tech-debt-freshness (weekly here) measured
# 4 on 2026-10-25, then a run on 2026-11-06 that could not read it (not covered).
record 2026-11-05 r1 'supply-chain | advise | scripts/dependency-audit.sh | 0 | 0 | pass'
record 2026-10-25 r0 'tech-debt-freshness | advise | scripts/lib/deps-dev.sh | 4 | 0 | fail'
record 2026-11-06 r2 'tech-debt-freshness | advise | scripts/lib/deps-dev.sh | - | 0 | not covered — deps.dev unreachable'

t "fresh: a nightly reading 2 days before --as-of counts (the registry's limit is 2 days)"
  qp --rows --as-of 2026-11-07
  expect_exit 0
  expect_row "${DIM}advise${TAB}met${TAB}1.00${TAB}0${TAB}0${TAB}advise${TAB}readings:2026-11-05:r1${TAB}-"

t "fresh: a not covered line is recorded but is not a reading; the last pass or fail is"
  expect_row "${TDIM}advise${TAB}below${TAB}0.00${TAB}4${TAB}0${TAB}advise${TAB}readings:2026-10-25:r0${TAB}-"

t "stale: 3 days is one too many for nightly: hollow, with the dates"
  qp --rows --as-of 2026-11-08
  expect_row "${DIM}advise${TAB}hollow${TAB}-${TAB}0${TAB}0${TAB}advise${TAB}readings:2026-11-05:r1${TAB}stale: read 2026-11-05, 3 day(s) before 2026-11-08; a nightly reading counts for 2"

t "stale control: weekly allows 14 days, so the same as-of keeps a 14-day-old weekly reading"
  expect_row "${TDIM}advise${TAB}below${TAB}0.00${TAB}4"

t "stale: 15 days is one too many for weekly"
  qp --rows --as-of 2026-11-09
  expect_row "${TDIM}advise${TAB}hollow${TAB}-${TAB}4${TAB}0${TAB}advise${TAB}readings:2026-10-25:r0${TAB}stale: read 2026-10-25, 15 day(s)"

t "replay: a line dated after --as-of is left out, as if not yet recorded"
  qp --rows --as-of 2026-11-04
  expect_row "${DIM}advise${TAB}hollow${TAB}-${TAB}-${TAB}0${TAB}advise${TAB}-${TAB}no reading on sparkle-readings as of 2026-11-04"

t "same bytes: two runs with the same --as-of print the same table, which names the date"
  qp --as-of 2026-11-07; first="$OUTPUT"
  qp --as-of 2026-11-07
  [ "$OUTPUT" = "$first" ] && _ok || _no "two runs differ" "$OUTPUT"
  expect_out "and the sparkle-readings branch, as of 2026-11-07."
  expect_out "| 2026-11-05 run r1 |"

t "bad line: a line on the branch that cannot be read fails the profile (exit 1)"
  b=$(mk_repo badline); git -C "$b" branch -qM main
  mkdir -p "$b/.sparkle"; printf '# Q\n\n```yaml\ndimensions:\n%s\n```\n' "$SC_ADV" > "$b/.sparkle/quality.md"
  git -C "$b" add -A && git -C "$b" commit -qm q
  blob=$(printf '2026-11-05\tr1\tnot-a-commit\tsupply-chain | advise | x | 0 | 0 | pass\n' | git -C "$b" hash-object -w --stdin)
  tree=$(printf '100644 blob %s\tsupply-chain.tsv\n' "$blob" | git -C "$b" mktree)
  tree=$(printf '040000 tree %s\treadings\n' "$tree" | git -C "$b" mktree)
  git -C "$b" update-ref refs/heads/sparkle-readings "$(git -C "$b" commit-tree "$tree" -m bad)"
  OUTPUT=$(cd "$b" && bash "$QP" --ref main --rows --as-of 2026-11-07 2>&1); STATUS=$?
  expect_exit 1
  expect_out "is not a full commit id"

t "bad line: a line for another dimension in a dimension's file fails the profile too"
  head_b=$(git -C "$b" rev-parse HEAD)
  blob=$(printf '2026-11-05\tr1\t%s\ttech-debt-freshness | advise | scripts/lib/deps-dev.sh | 0 | 0 | pass\n' "$head_b" | git -C "$b" hash-object -w --stdin)
  tree=$(printf '100644 blob %s\tsupply-chain.tsv\n' "$blob" | git -C "$b" mktree)
  tree=$(printf '040000 tree %s\treadings\n' "$tree" | git -C "$b" mktree)
  git -C "$b" update-ref refs/heads/sparkle-readings "$(git -C "$b" commit-tree "$tree" -m wrong-id)"
  OUTPUT=$(cd "$b" && bash "$QP" --ref main --rows --as-of 2026-11-07 2>&1); STATUS=$?
  expect_exit 1
  expect_out "the line is for tech-debt-freshness"

t "counts (§ The tech-debt trend, nightly): a line carrying a counts field is read like any other"
  blob=$(printf '2026-11-05\tr1\t%s\tsupply-chain | advise | scripts/dependency-audit.sh | 0 | 0 | pass\tdebt=3 todo=2 large=1\n' "$head_b" | git -C "$b" hash-object -w --stdin)
  tree=$(printf '100644 blob %s\tsupply-chain.tsv\n' "$blob" | git -C "$b" mktree)
  tree=$(printf '040000 tree %s\treadings\n' "$tree" | git -C "$b" mktree)
  git -C "$b" update-ref refs/heads/sparkle-readings "$(git -C "$b" commit-tree "$tree" -m counts)"
  OUTPUT=$(cd "$b" && bash "$QP" --ref main --rows --as-of 2026-11-07 2>&1); STATUS=$?
  expect_exit 0
  expect_row "${DIM}advise${TAB}met${TAB}1.00${TAB}0${TAB}0${TAB}advise${TAB}readings:2026-11-05:r1"

t "counts: a counts field that is not <key>=<n> pairs fails the profile, as any bad line does"
  blob=$(printf '2026-11-05\tr1\t%s\tsupply-chain | advise | scripts/dependency-audit.sh | 0 | 0 | pass\tdebt=3 debt=4\n' "$head_b" | git -C "$b" hash-object -w --stdin)
  tree=$(printf '100644 blob %s\tsupply-chain.tsv\n' "$blob" | git -C "$b" mktree)
  tree=$(printf '040000 tree %s\treadings\n' "$tree" | git -C "$b" mktree)
  git -C "$b" update-ref refs/heads/sparkle-readings "$(git -C "$b" commit-tree "$tree" -m dup-key)"
  OUTPUT=$(cd "$b" && bash "$QP" --ref main --rows --as-of 2026-11-07 2>&1); STATUS=$?
  expect_exit 1
  expect_out "counts 'debt=3 debt=4' are not <key>=<n> pairs"

t "release: a chosen release dimension reads hollow, and needs no --as-of"
  rr=$(mk_repo release); mkdir -p "$rr/.sparkle"
  printf '# Q\n\n```yaml\ndimensions:\n  - id: capacity-scalability\n    mode: advise\n```\n' > "$rr/.sparkle/quality.md"
  OUTPUT=$(cd "$rr" && bash "$QP" --ref HEAD --rows 2>&1); STATUS=$?
  expect_exit 0
  expect_row "dimension${TAB}performs-and-scales${TAB}capacity-scalability${TAB}advise${TAB}hollow"
  expect_out "no release reading"

# ---------------------------------------------------------------------------
# the `scheduled` check: enforce on a scheduled dimension needs the generated workflow that records it
# ---------------------------------------------------------------------------

t "scheduled: enforce with no scheduled workflow is refused, with the reason"
  new_proj "$SC_ENF"
  in_proj bash "$TOPO"
  expect_exit 1
  expect_out "scheduled supply-chain"
  expect_out "no .github/workflows/sparkle-quality-nightly.yml"

t "scheduled control: advise needs no workflow"
  printf '# Q\n\n```yaml\ndimensions:\n  - id: supply-chain\n    mode: advise\n```\n' > "$TEST_TMP/adv.md"
  in_proj bash "$TOPO" "$TEST_TMP/adv.md"
  expect_exit 0

t "scheduled: a per-phase override gets no scheduled job, so it is still refused"
  printf '# Q\n\n```yaml\ndimensions:\n  - id: supply-chain\n    mode: enforce\n    cadence: per-phase\n```\n' > "$TEST_TMP/pp.md"
  in_proj bash "$TOPO" "$TEST_TMP/pp.md"
  expect_exit 1
  expect_out "only at nightly and weekly"

t "QC: the generator writes the nightly file even while the scheduled check refuses (it is what that check waits for)"
  in_proj bash "$CI_SH"
  expect_exit 0
  expect_out "wrote .github/workflows/sparkle-quality-nightly.yml"

t "scheduled control: with the generated workflow, enforce is allowed"
  in_proj bash "$TOPO"
  expect_exit 0

t "scheduled: a hand-edited scheduled workflow is refused, naming the --check failure"
  cp "$P/$NIGHTLY" "$TEST_TMP/nightly.keep"
  sed -i 's/17 3 \* \* \*/0 0 * * */' "$P/$NIGHTLY"
  in_proj bash "$TOPO"
  expect_exit 1
  expect_out "scripts/quality-ci.sh --check does not pass"
  expect_out "edited    "
  cp "$TEST_TMP/nightly.keep" "$P/$NIGHTLY"

t "scheduled: a weekly override is run by the weekly file"
  printf '# Q\n\n```yaml\ndimensions:\n  - id: supply-chain\n    mode: enforce\n    cadence: weekly\n```\n' > "$TEST_TMP/wk.md"
  in_proj bash "$CI_SH" --quality "$TEST_TMP/wk.md"
  expect_out "wrote .github/workflows/sparkle-quality-weekly.yml"
  expect_out "removed .github/workflows/sparkle-quality-nightly.yml"
  in_proj bash "$TOPO" "$TEST_TMP/wk.md"
  expect_exit 0
  in_proj bash "$CI_SH"

# ---------------------------------------------------------------------------
# The scheduled workflow, and --check
# ---------------------------------------------------------------------------

t "QC: the nightly file runs the audit in a read-only job, then the record step in the one job that can write"
  OUTPUT=$(cat "$P/$NIGHTLY")
  expect_out "#   runs: supply-chain (enforce, nightly) with scripts/dependency-audit.sh"
  expect_out "    - cron: '17 3 * * *'"
  expect_out "  workflow_dispatch:"
  expect_out $'permissions:
  contents: read

jobs:
  readings:'
  expect_out $'    needs: readings
    runs-on: ubuntu-latest
    permissions:
      contents: write
      issues: write
    steps:'
  expect_no_out "concurrency"
  expect_out "          ref: v$VERSION"
  expect_out "bash ../.sparkle-plugin/scripts/dependency-audit.sh --as-of \"\$(date -u +%Y-%m-%d)\" . > ../dependency-audit.out || true"
  expect_out 'run: bash ../.sparkle-plugin/scripts/readings-record.sh --date "$(date -u +%Y-%m-%d)" --run "$RUN_ID" --from ../dependency-audit.out supply-chain'

t "QC: the per-pr file no longer lists a dimension a scheduled file runs, and its verdict passes --as-of"
  OUTPUT=$(cat "$P/$PERPR")
  expect_no_out "not covered: supply-chain"
  expect_out '--base "$BASE_REF" --as-of "$(date -u +%Y-%m-%d)"'

t "QC control: --check passes over the generated files"
  in_proj bash "$CI_SH" --check
  expect_exit 0

t "scheduled: an edit with its hash recomputed is still not what this Sparkle writes"
  sed -i 's/  issues: write/  issues: write\n  pull-requests: write/' "$P/$NIGHTLY"; rehash "$P/$NIGHTLY"
  in_proj bash "$CI_SH" --check
  expect_exit 1
  expect_out "scheduled "
  expect_no_out "edited    "
  cp "$TEST_TMP/nightly.keep" "$P/$NIGHTLY"

t "pin: a scheduled file pinned at another Sparkle"
  sed -i "s/          ref: v$VERSION/          ref: v0.0.1/" "$P/$NIGHTLY"; rehash "$P/$NIGHTLY"
  in_proj bash "$CI_SH" --check
  expect_exit 1
  expect_out "pin       $NIGHTLY runs Sparkle v0.0.1"
  cp "$TEST_TMP/nightly.keep" "$P/$NIGHTLY"

t "files: the nightly file the topology asks for is missing"
  mv "$P/$NIGHTLY" "$TEST_TMP/nightly.moved"
  in_proj bash "$CI_SH" --check
  expect_exit 1
  expect_out "files     $NIGHTLY not found"
  mv "$TEST_TMP/nightly.moved" "$P/$NIGHTLY"

t "files: a weekly file nothing asks for"
  cp "$P/$NIGHTLY" "$P/$WEEKLY"
  in_proj bash "$CI_SH" --check
  expect_exit 1
  expect_out "files     $WEEKLY: no enforce or advise dimension runs weekly"
  rm -f "$P/$WEEKLY"

t "files: a sparkle-quality file for a cadence Sparkle never generates"
  cp "$P/$NIGHTLY" "$P/.github/workflows/sparkle-quality-release.yml"
  in_proj bash "$CI_SH" --check
  expect_exit 1
  expect_out "sparkle-quality-release.yml: Sparkle generates no file for that cadence"
  rm -f "$P/.github/workflows/sparkle-quality-release.yml"

t "verdict: a verdict step without --as-of"
  sed -i 's/ --as-of "$(date -u +%Y-%m-%d)"//' "$P/$PERPR"; rehash "$P/$PERPR"
  in_proj bash "$CI_SH" --check
  expect_exit 1
  expect_out "does not pass --as-of"
  in_proj bash "$CI_SH"

t "QC: turning the dimension off removes the nightly file"
  printf '# Q\n\n```yaml\ndimensions: []\n```\n' > "$TEST_TMP/none.md"
  in_proj bash "$CI_SH" --quality "$TEST_TMP/none.md"
  expect_out "removed .github/workflows/sparkle-quality-nightly.yml"
  [ ! -e "$P/$NIGHTLY" ] && _ok || _no "the nightly file is still there"
  in_proj bash "$CI_SH"

# ---------------------------------------------------------------------------
# The verdict: an enforced scheduled dimension, fresh or stale
# ---------------------------------------------------------------------------

git -C "$P" add -A && git -C "$P" commit -qm "workflows" && git -C "$P" push -q origin main
record 2026-11-05 n1 'supply-chain | enforce | scripts/dependency-audit.sh | 0 | 0 | pass'

t "verdict: a fresh, met reading gives no FAIL line for it; the last line names the date"
  qp --verdict --as-of 2026-11-06
  expect_no_out "supply-chain"
  expect_out "(as of 2026-11-06)"

t "verdict: the same reading, stale, fails by name"
  qp --verdict --as-of 2026-11-09
  expect_exit 1
  expect_out "FAIL${TAB}protects-people-and-data${TAB}supply-chain${TAB}hollow${TAB}-${TAB}stale: read 2026-11-05"

t "verdict: a reading on the branch counts as measured; before it, nothing is"
  qp --verdict --as-of 2026-11-04
  expect_exit 0
  expect_out "nothing measured yet — verdict not applied (as of 2026-11-04)"

# ---------------------------------------------------------------------------
# stale: the registry's stale_after block
# ---------------------------------------------------------------------------

# mk_root -- a plugin root with the real taxonomy and registry, and an empty file at every
# checker path, so only the block a case changes can fail.
mk_root() {
  R=$(mktemp -d "$TEST_TMP/root.XXXXXX")
  mkdir -p "$R/context"
  cp "$REPO_ROOT/context/canonical-taxonomy.md" "$R/context/"
  tr -d '\r' < "$REPO_ROOT/context/quality-registry.yaml" > "$R/context/quality-registry.yaml"
  awk -f "$REPO_ROOT/scripts/lib/quality-registry-parse.awk" "$R/context/quality-registry.yaml" \
    | awk -F'\t' '$4 == "checker" { v = $5; gsub(/[][ ]/, "", v); n = split(v, a, ","); for (i = 1; i <= n; i++) if (a[i] != "") print a[i] }' \
    | while IFS= read -r p; do mkdir -p "$R/$(dirname "$p")"; : > "$R/$p"; done
}
reg_check() { OUTPUT=$(bash "$REPO_ROOT/scripts/quality-registry-check.sh" "$R" 2>&1); STATUS=$?; }

t "stale control: the shipped block passes"
  mk_root; reg_check
  expect_exit 0

t "stale: a cadence missing from the block"
  mk_root; sed -i '/^  weekly: 14 days$/d' "$R/context/quality-registry.yaml"; reg_check
  expect_exit 1
  expect_out "FAIL  stale     the stale_after block has no weekly row"

t "stale: a limit with no unit, and release in days"
  mk_root; sed -i 's/^  nightly: 2 days$/  nightly: 2/; s/^  release: 2 releases$/  release: 2 days/' "$R/context/quality-registry.yaml"; reg_check
  expect_exit 1
  expect_out "FAIL  stale     nightly: '2'"
  expect_out "FAIL  stale     release: '2 days'"

t "stale: a cadence that is not scheduled, and no block at all"
  mk_root; sed -i 's/^  weekly: 14 days$/  weekly: 14 days\n  per-pr: 1 days/' "$R/context/quality-registry.yaml"; reg_check
  expect_exit 1
  expect_out "'per-pr' — only nightly, weekly and release"
  mk_root; sed -i '/^stale_after:$/,/^  release: 2 releases$/d' "$R/context/quality-registry.yaml"; reg_check
  expect_exit 1
  expect_out "no 'stale_after:' block"
