#!/usr/bin/env bash
# Tests for scripts/ci-repair-gate.sh (ROADMAP.md Phase 93; docs/quality-programme-design.md § Repairing a failing pull-request check):
# may a failing pull-request check be repaired, and was the repair commit one Sparkle may push.
#
# Nothing here reaches GitHub. `gh` is a stub first on PATH, and the first case proves it is the
# one that runs (the stub logs every call it gets; a run that logged nothing ran no stub). The
# stub prints what the real call's --jq would give, so no case needs jq:
#   pr view      GH_VIEW (a tab row: number, state, head sha), GH_VIEW_ERR on stderr, exit GH_VIEW_RC
#   pr checks    GH_CHECKS (tab rows: bucket, name, link, workflow), exit GH_CHECKS_RC
#   run view N   $GH_RUNS/N.log, or exit 1 when there is none
#   run list     GH_BASE (the latest run's conclusion on the base branch; default success)

# shellcheck source=../lib/assert.sh
. "$ASSERT"

GATE="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/ci-repair-gate.sh"
TAB=$'\t'

GH_STUB=$(mktemp -d "$TEST_TMP/ghstub.XXXXXX")
GH_RUNS=$(mktemp -d "$TEST_TMP/runs.XXXXXX")
GH_LOG="$TEST_TMP/gh.log"
cat > "$GH_STUB/gh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$GH_LOG"
case "$1 $2" in
  "pr view")
    [ -z "${GH_VIEW:-}" ] || printf '%s\n' "$GH_VIEW"
    [ -z "${GH_VIEW_ERR:-}" ] || printf '%s\n' "$GH_VIEW_ERR" >&2
    exit "${GH_VIEW_RC:-0}" ;;
  "pr checks")
    [ -z "${GH_CHECKS:-}" ] || printf '%s\n' "$GH_CHECKS"
    exit "${GH_CHECKS_RC:-1}" ;;
  "run view")
    if [ -f "$GH_RUNS/$3.log" ]; then cat "$GH_RUNS/$3.log"; exit 0; fi
    echo "run $3 not found" >&2; exit 1 ;;
  "run list") printf '%s\n' "${GH_BASE:-success}"; exit 0 ;;
esac
exit 99
STUB
chmod +x "$GH_STUB/gh"

# mk_fx — a repo on feat/x with one tracked file past origin/main, and origin's URL set.
mk_fx() {
  local r
  r=$(mk_repo)
  git -C "$r" remote add origin https://github.com/acme/widgets.git
  git -C "$r" update-ref refs/remotes/origin/main HEAD
  git -C "$r" checkout -q -b feat/x
  mkdir -p "$r/src"; printf 'a\n' > "$r/src/a.ts"
  git -C "$r" add -A && git -C "$r" commit -qm "work"
  printf '%s' "$r"
}

# repair_commit <repo> <n> — a repair commit carrying attempt n's trailer.
repair_commit() {
  printf 'fix %s\n' "$2" >> "$1/src/a.ts"
  git -C "$1" add -A
  git -C "$1" commit -q -m "fix: repair" -m "Sparkle-CI-Repair: attempt $2 of 3 (tests)"
}

headof() { git -C "$1" rev-parse HEAD; }
link() { printf 'https://github.com/acme/widgets/actions/runs/%s/job/9' "$1"; }

# run_gate <repo> <args>... — the gate against the stub. Sets OUTPUT and STATUS.
GH_VIEW="" GH_VIEW_ERR="" GH_VIEW_RC=0 GH_CHECKS="" GH_CHECKS_RC=1 GH_BASE=success
run_gate() {
  local r="$1"; shift
  : > "$GH_LOG"
  OUTPUT=$(GH_LOG="$GH_LOG" GH_RUNS="$GH_RUNS" GH_VIEW="$GH_VIEW" GH_VIEW_ERR="$GH_VIEW_ERR" \
    GH_VIEW_RC="$GH_VIEW_RC" GH_CHECKS="$GH_CHECKS" GH_CHECKS_RC="$GH_CHECKS_RC" GH_BASE="$GH_BASE" \
    GH_TOKEN=fake GH_REPO=acme/widgets TMPDIR="$TEST_TMP" PATH="$GH_STUB:$PATH" \
    bash "$GATE" --root "$r" --base origin/main "$@" 2>&1)
  STATUS=$?
}

# open_pr <repo> — the PR is open and at the repo's HEAD.
open_pr() { GH_VIEW="7${TAB}OPEN${TAB}$(headof "$1")"; GH_VIEW_ERR=""; GH_VIEW_RC=0; }

expect_gh_calls() { # expect_gh_calls <n>
  local got
  got=$(grep -c . "$GH_LOG" 2>/dev/null)
  if [ "${got:-0}" = "$1" ]; then _ok; else _no "expected $1 gh call(s), got ${got:-0}"; fi
}
expect_first_line() { # the block report leads with what it is
  case "$(printf '%s\n' "$OUTPUT" | head -1)" in
    "$1"*) _ok ;;
    *) _no "expected the first line to start: $1" "$OUTPUT" ;;
  esac
}

printf 'src/a.ts:12: error TS2322: Type string is not assignable\n' > "$GH_RUNS/111.log"
printf 'FAIL tests/b.test.ts\n  at /home/runner/work/widgets/widgets/src/a.ts:12:3\n' > "$GH_RUNS/112.log"

r=$(mk_fx)
open_pr "$r"
GH_CHECKS="fail${TAB}tests${TAB}$(link 111)${TAB}CI"

t "G0 control: the stub gh is the one that runs, and the gate called it"
  found=$(PATH="$GH_STUB:$PATH" command -v gh)
  if [ "$found" = "$GH_STUB/gh" ]; then _ok; else _no "gh on PATH is $found, not the stub $GH_STUB/gh"; fi
  run_gate "$r"
  if [ -s "$GH_LOG" ]; then _ok; else _no "the stub logged no call, so the gate did not use it" "$OUTPUT"; fi

t "G1: a failing check whose log names a tracked file may be repaired, as attempt 1 of 3"
  run_gate "$r"
  expect_exit 0
  expect_first_line "ci-repair-gate: PROCEED attempt 1 of 3"
  expect_out "failing: tests${TAB}111${TAB}"
  if [ -s "$r/.sparkle/.local/ci-repair/ci-111.log" ]; then _ok; else _no "the failing log was not written under .sparkle/.local/ci-repair"; fi

t "G1: it asked for the failing log of that run, and for the base branch's latest run of the workflow"
  if grep -q '^run view 111 --log-failed$' "$GH_LOG" && grep -q '^run list --branch main --workflow CI --limit 1 --json conclusion' "$GH_LOG"; then _ok
  else _no "gh calls" "$(cat "$GH_LOG")"; fi

t "G1: --out puts the log elsewhere"
  run_gate "$r" --out "$TEST_TMP/elsewhere"
  expect_exit 0
  if [ -s "$TEST_TMP/elsewhere/ci-111.log" ]; then _ok; else _no "no log in --out"; fi

t "G2: two attempts used, the third is allowed (control for the cap)"
  r2=$(mk_fx); repair_commit "$r2" 1; repair_commit "$r2" 2; open_pr "$r2"
  run_gate "$r2"
  expect_exit 0
  expect_first_line "ci-repair-gate: PROCEED attempt 3 of 3"

t "G3: three attempts used, the fourth is refused, leads with what the human does, and asks GitHub nothing"
  r3=$(mk_fx); repair_commit "$r3" 1; repair_commit "$r3" 2; repair_commit "$r3" 3; open_pr "$r3"
  run_gate "$r3"
  expect_exit 1
  expect_first_line "ci-repair-gate: BLOCKED cap-spent — you: "
  expect_out "attempts used: 3 of 3"
  expect_gh_calls 0

t "G3: a trailer that is not a trailer line (mentioned mid-sentence) does not count"
  r3b=$(mk_fx)
  for n in 1 2 3; do
    printf 'x%s\n' "$n" >> "$r3b/src/a.ts"; git -C "$r3b" add -A
    git -C "$r3b" commit -q -m "chore: talks about Sparkle-CI-Repair: attempt $n of 3 in prose" -m "see above, Sparkle-CI-Repair: attempt $n of 3"
  done
  open_pr "$r3b"
  run_gate "$r3b"
  expect_exit 0
  expect_first_line "ci-repair-gate: PROCEED attempt 1 of 3"

# The cases above pointed the stub at other repos; the rest read $r again.
open_pr "$r"
GH_CHECKS="fail${TAB}tests${TAB}$(link 111)${TAB}CI"

t "G4: an external check (its link is not an Actions run) is outside the repo"
  GH_CHECKS="fail${TAB}deploy-preview${TAB}https://vercel.example/d/abc${TAB}"
  run_gate "$r"
  expect_exit 1
  expect_first_line "ci-repair-gate: BLOCKED outside-repo — you: "
  expect_out "an external check"
  t "G4: and no run log was fetched for it"
  if grep -q '^run view' "$GH_LOG"; then _no "fetched a log for an external check" "$(cat "$GH_LOG")"; else _ok; fi

t "G4: an Actions run of another repository is outside this one"
  GH_CHECKS="fail${TAB}tests${TAB}https://github.com/other/thing/actions/runs/111/job/9${TAB}CI"
  run_gate "$r"
  expect_exit 1
  expect_out "belongs to other/thing"

t "G5: a log that names a runner or network failure is outside the repo, even when it names a file"
  printf 'fatal: Could not resolve host: github.com\nsrc/a.ts\n' > "$GH_RUNS/113.log"
  GH_CHECKS="fail${TAB}tests${TAB}$(link 113)${TAB}CI"
  run_gate "$r"
  expect_exit 1
  expect_first_line "ci-repair-gate: BLOCKED outside-repo — you: "
  expect_out "a runner, network or credentials failure"

t "G5: a missing secret ('Input required and not supplied') is outside the repo"
  printf 'Error: Input required and not supplied: token\n' > "$GH_RUNS/114.log"
  GH_CHECKS="fail${TAB}publish${TAB}$(link 114)${TAB}CI"
  run_gate "$r"
  expect_exit 1
  expect_out "a runner, network or credentials failure"

t "G6: a log that names no file the repository tracks is not shown to be the repo's"
  printf 'Error: Process completed with exit code 1.\n' > "$GH_RUNS/115.log"
  GH_CHECKS="fail${TAB}tests${TAB}$(link 115)${TAB}CI"
  run_gate "$r"
  expect_exit 1
  expect_first_line "ci-repair-gate: BLOCKED outside-repo — you: "
  expect_out "names no file this repository tracks"

t "G6: a runner path is matched by its repo-relative tail (control)"
  GH_CHECKS="fail${TAB}tests${TAB}$(link 112)${TAB}CI"
  run_gate "$r"
  expect_exit 0

t "G7: one repairable and one external check: proceed on the first, report the second"
  GH_CHECKS="fail${TAB}tests${TAB}$(link 111)${TAB}CI
fail${TAB}deploy-preview${TAB}https://vercel.example/d/abc${TAB}"
  run_gate "$r"
  expect_exit 0
  expect_out "failing: tests${TAB}111"
  expect_out "outside: deploy-preview"

t "G7: two jobs of one run fetch that run's log once"
  GH_CHECKS="fail${TAB}tests${TAB}$(link 111)${TAB}CI
fail${TAB}lint${TAB}$(link 111)${TAB}CI"
  run_gate "$r"
  expect_exit 0
  n=$(grep -c '^run view 111' "$GH_LOG")
  if [ "$n" = 1 ]; then _ok; else _no "run 111's log fetched $n times"; fi

t "G8: a workflow that also failed on the base branch failed before the PR: red-on-base"
  GH_CHECKS="fail${TAB}tests${TAB}$(link 111)${TAB}CI"
  GH_BASE=failure
  run_gate "$r"
  expect_exit 1
  expect_first_line "ci-repair-gate: BLOCKED red-on-base — you: "
  GH_BASE=success

t "G9: a failing log that cannot be fetched is no-log"
  GH_CHECKS="fail${TAB}tests${TAB}$(link 999)${TAB}CI"
  run_gate "$r"
  expect_exit 1
  expect_first_line "ci-repair-gate: BLOCKED no-log — you: "
  GH_CHECKS="fail${TAB}tests${TAB}$(link 111)${TAB}CI"

t "G10: no open PR for the branch"
  GH_VIEW=""; GH_VIEW_ERR='no pull requests found for branch "feat/x"'; GH_VIEW_RC=1
  run_gate "$r"
  expect_exit 1
  expect_first_line "ci-repair-gate: BLOCKED no-pr — you: "
  open_pr "$r"

t "G10: a merged PR is not repaired"
  GH_VIEW="7${TAB}MERGED${TAB}$(headof "$r")"
  run_gate "$r"
  expect_exit 1
  expect_first_line "ci-repair-gate: BLOCKED no-pr — you: "
  open_pr "$r"

t "G11: the local HEAD is not the PR's head: the logs would be of another commit"
  GH_VIEW="7${TAB}OPEN${TAB}0000000000000000000000000000000000000000"
  run_gate "$r"
  expect_exit 1
  expect_first_line "ci-repair-gate: BLOCKED stale — you: "
  open_pr "$r"

t "G12: nothing failed: passing and pending are not repaired (exit 3)"
  GH_CHECKS="pass${TAB}tests${TAB}$(link 111)${TAB}CI
pending${TAB}lint${TAB}$(link 111)${TAB}CI"
  run_gate "$r"
  expect_exit 3
  expect_first_line "ci-repair-gate: NOTHING-TO-REPAIR"

t "G12: a cancelled check needs a re-run, not a code change (exit 3)"
  GH_CHECKS="cancel${TAB}tests${TAB}$(link 111)${TAB}CI"
  run_gate "$r"
  expect_exit 3
  expect_out "re-run"
  GH_CHECKS="fail${TAB}tests${TAB}$(link 111)${TAB}CI"

t "G13: gh not logged in (exit 4) is exit 2, never a pass"
  GH_VIEW=""; GH_VIEW_ERR="To get started with GitHub CLI, please run: gh auth login"; GH_VIEW_RC=4
  run_gate "$r"
  expect_exit 2
  expect_out "not logged in"
  open_pr "$r"

t "G14: no override flags, and a base that is not there is exit 2"
  run_gate "$r" --force
  expect_exit 2
  expect_out "no override flags"
  OUTPUT=$(bash "$GATE" --root "$r" --base origin/nope 2>&1); STATUS=$?
  expect_exit 2
  expect_out "base ref not found"

# --- AFTER: the repair commit, before it is pushed ------------------------------------------

t "A0: a repair commit on top, numbered one more than before, is ok"
  ra=$(mk_fx); before=$(headof "$ra"); repair_commit "$ra" 1
  run_gate "$ra" --after "$before"
  expect_exit 0
  expect_out "AFTER ok attempt 1 of 3"

t "A1: HEAD still the old tip: there is no repair commit"
  run_gate "$ra" --after "$(headof "$ra")"
  expect_exit 1
  expect_out "A1 grew"

t "A1: an amended tip is a rewrite of history"
  rb=$(mk_fx); before=$(headof "$rb"); repair_commit "$rb" 1
  old=$(headof "$rb")
  git -C "$rb" reset -q --hard "$before"
  git -C "$rb" commit -q --allow-empty -m "rewritten" -m "Sparkle-CI-Repair: attempt 1 of 3 (tests)"
  run_gate "$rb" --after "$old"
  expect_exit 1
  expect_out "history was rewritten"

t "A2: a commit with no trailer is not a repair Sparkle can count"
  rc=$(mk_fx); before=$(headof "$rc")
  printf 'z\n' >> "$rc/src/a.ts"; git -C "$rc" add -A; git -C "$rc" commit -q -m "fix: no trailer"
  run_gate "$rc" --after "$before"
  expect_exit 1
  expect_out "A2 trailer"

t "A2: the trailer must be one more than the count at the old tip"
  rd=$(mk_fx); repair_commit "$rd" 1; before=$(headof "$rd"); repair_commit "$rd" 1
  run_gate "$rd" --after "$before"
  expect_exit 1
  expect_out "attempt 2 of 3"

t "A2: a fourth attempt is over the cap"
  re=$(mk_fx); repair_commit "$re" 1; repair_commit "$re" 2; repair_commit "$re" 3; before=$(headof "$re"); repair_commit "$re" 4
  run_gate "$re" --after "$before"
  expect_exit 1
  expect_out "over the cap of 3"

t "A3: origin/<branch> not an ancestor of HEAD: a push would need --force"
  rf=$(mk_fx); before=$(headof "$rf")
  git -C "$rf" commit -q --allow-empty -m "remote-only"
  git -C "$rf" update-ref refs/remotes/origin/feat/x HEAD
  git -C "$rf" reset -q --hard "$before"
  repair_commit "$rf" 1
  run_gate "$rf" --after "$before"
  expect_exit 1
  expect_out "A3 pushable"
  expect_out "--force"

t "A3 control: origin/<branch> at the old tip is an ancestor, so the push is plain"
  rg=$(mk_fx); before=$(headof "$rg")
  git -C "$rg" update-ref refs/remotes/origin/feat/x "$before"
  repair_commit "$rg" 1
  run_gate "$rg" --after "$before"
  expect_exit 0

# --- bug hunt 2026-11-13 (hunter C) -------------------------------------------------------------

# CR-2: the check's repository was compared to origin by substring, so a check from acme/widgets
# counted as this repository's when origin is acme/widgets-v2 (or notacme/widgets).
t "CR-2: a check run of acme/widgets is outside the repo when origin is acme/widgets-v2"
  rv=$(mk_fx)
  git -C "$rv" remote set-url origin https://github.com/acme/widgets-v2.git
  open_pr "$rv"
  GH_CHECKS="fail${TAB}tests${TAB}$(link 111)${TAB}CI"
  run_gate "$rv"
  expect_exit 1
  expect_first_line "ci-repair-gate: BLOCKED outside-repo — you: "
  expect_out "belongs to acme/widgets, not this repository"

t "CR-2: a check run of acme/widgets is outside the repo when origin is notacme/widgets"
  git -C "$rv" remote set-url origin https://github.com/notacme/widgets.git
  run_gate "$rv"
  expect_exit 1
  expect_out "belongs to acme/widgets, not this repository"

t "CR-2 control: the same repository under an ssh remote and a different case is this repo"
  git -C "$rv" remote set-url origin git@github.com:Acme/Widgets.git
  run_gate "$rv"
  expect_exit 0
  expect_first_line "ci-repair-gate: PROCEED attempt 1 of 3"

t "CR-2 control: an https remote with no .git and a trailing slash is this repo"
  git -C "$rv" remote set-url origin https://github.com/acme/widgets/
  run_gate "$rv"
  expect_exit 0

# CR-3: the tracked-file list must come from git with quoting of non-ASCII names off, or a log's
# path to src/guia.ts-with-an-accent never matches the quoted "src/gu\303\255a.ts" in the list.
t "CR-3: the tracked list is read with core.quotepath=off"
  shim=$(mktemp -d "$TEST_TMP/gitshim.XXXXXX")
  real_git=$(command -v git)
  printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "$GIT_SHIM_LOG"\nexec "%s" "$@"\n' "$real_git" > "$shim/git"
  chmod +x "$shim/git"
  : > "$TEST_TMP/git-shim.log"; open_pr "$r"; GH_CHECKS="fail${TAB}tests${TAB}$(link 111)${TAB}CI"
  GIT_SHIM_LOG="$TEST_TMP/git-shim.log" PATH="$shim:$PATH" run_gate "$r"
  if grep -q 'core.quotepath=off ls-files' "$TEST_TMP/git-shim.log"; then _ok
  else _no "no 'ls-files' call carried core.quotepath=off" "$(grep ls-files "$TEST_TMP/git-shim.log")"; fi
