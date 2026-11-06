#!/usr/bin/env bash
# Bug-hunt repros, 2026-11-06 area B: scripts/quality-profile.sh (the sparkle profile and its
# --verdict, "usable as a CI step"). Gated: see gate.sh. Each case asserts the CORRECT behaviour.

# shellcheck source=gate.sh
. "$(dirname "${BASH_SOURCE[0]}")/gate.sh"

PROFILE="$BUGHUNT_ROOT/scripts/quality-profile.sh"
TAB=$'\t'

# --- BUG-152 ---------------------------------------------------------------------------
# The profile orders the metadata branch's task files by the newest commit that touched each
# (`git log --topo-order --name-only <ref> -- .sparkle/tasks/`), and gives any file the log
# does not show rank 0, the NEWEST. In a shallow clone (actions/checkout's default
# fetch-depth is 1) the log has one commit, a grafted root that lists every file, so every task
# ties at rank 0 and the order falls back to the path: the alphabetically last task becomes
# "the newest reading". Here the really-newest task, a-new, failed regression-safety, and the
# older z-old passed it: a full clone says below, a shallow one says met, and --verdict would
# say the project sparkles. A fix may instead refuse a shallow history (exit 2); either is
# accepted.

mk_profile_repo() {
  local d
  d=$(mk_repo profile)
  git -C "$d" branch -M meta
  mkdir -p "$d/.sparkle/tasks"
  # task <slug> <measured> <result>, one commit each, in that order.
  local s m r
  for spec in "z-old 0 pass" "a-new 3 fail"; do
    read -r s m r <<< "$spec"
    printf '# %s\n\n## Trust Ledger\n\n- phase: 1\n  quality:   # dimension | mode | checker | measured | threshold | result\n    - regression-safety | enforce | agents/build-verifier-agent.md | %s | 0 | %s\n  quality_off_by_default: 36\n  phase_gate: {verdict: approved}\n' \
      "$s" "$m" "$r" > "$d/.sparkle/tasks/$s.md"
    { git -C "$d" add -A; git -C "$d" commit -qm "close $s"; } >/dev/null 2>&1
  done
  printf '%s' "$d"
}

# profile_rows <repo> -- the profile's rows for branch meta, run from the repo root.
profile_rows() {
  OUTPUT=$(cd "$1" && bash "$PROFILE" --ref meta --rows 2>&1)
  STATUS=$?
}

t "BUG-152: a shallow clone does not make an older task's reading the newest (or is refused)"
if ! bug_gate BUG-152; then
  src=$(mk_profile_repo)
  shallow=$(mktemp -d "$TEST_TMP/shallow.XXXXXX")
  git -C "$shallow" init -q
  git -C "$shallow" fetch -q --depth 1 "$src" meta:meta 2>/dev/null
  if [ "$(git -C "$shallow" rev-parse --is-shallow-repository)" != true ]; then
    STATUS=1 OUTPUT="fixture: the fetch did not make a shallow repository"; expect_exit 0
  fi
  profile_rows "$shallow"
  if [ "$STATUS" = 2 ]; then
    expect_exit 2
  else
    expect_out "regression-safety${TAB}enforce${TAB}below${TAB}0.00${TAB}3${TAB}0${TAB}-${TAB}a-new:phase-1"
  fi
fi

t "BUG-152 control: with the full history the newest task's reading counts"
  src=$(mk_profile_repo)
  profile_rows "$src"
  expect_exit 0
  expect_out "regression-safety${TAB}enforce${TAB}below${TAB}0.00${TAB}3${TAB}0${TAB}-${TAB}a-new:phase-1"
