#!/usr/bin/env bash
# Tests for scripts/outcome-git.sh — the git outcome questions (ROADMAP.md Phase 22):
# after a closed task merged, was one of its commits reverted, or did a fix commit touch
# its files, within --days N, judged against --as-of <date>?
#
# Every repo is a real throwaway git repo with dated commits, so the window is tested
# against git's own dates, never the clock. Each rule has a control that must NOT count:
#   1. a revert counts only inside the window; one after it, or after --as-of, does not.
#   2. a fix commit counts only on the task's own files, inside the window, and only when
#      its subject is a fix type (`fix:`, `fix(x)!:`, any case, or `hotfix:`), never
#      `fixture:` or `feat:`; the task's own commits are never its fixes.
#   3. a window that has not closed by --as-of reads `open`, never `clean`.
#   4. a task whose landing commit carries none of its code reads `unknown`, never `clean`.
#   5. phase close-outs (<slug>-phaseN-closeout.md) are not tasks.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
OG="${OUTCOME_GIT:-$ROOT/scripts/outcome-git.sh}"

run_og() {
  OUTPUT=$(bash "$OG" "$@" 2>&1)
  STATUS=$?
}

TAB=$'\t'

# on <date> <git args>... -- a git command whose commit (if it makes one) is dated noon UTC
# on <date>, author and committer both.
on() {
  local d="$1"; shift
  GIT_AUTHOR_DATE="${d}T12:00:00Z" GIT_COMMITTER_DATE="${d}T12:00:00Z" git "$@"
}

# new_repo -- a baselined repo on branch main, dated well before every case's merge.
new_repo() {
  local r
  r=$(mk_repo)
  git -C "$r" branch -qM main
  printf '%s' "$r"
}

# put <repo> <file> <text> -- appends a line to a file (creates it and its folder).
put() {
  mkdir -p "$1/$(dirname "$2")"
  printf '%s\n' "$3" >> "$1/$2"
}

# land_merge <repo> <slug> <date> <file>... -- the task's code on feat/<slug>, then its
# close-out on the same branch, merged into main with --no-ff on <date> (what a GitHub
# merge commit and /sparkle:close's local merge both make). Sets TASK_COMMIT (its code
# commit) and LANDED (the merge commit).
land_merge() {
  local r="$1" slug="$2" d="$3" f; shift 3
  git -C "$r" checkout -q -b "feat/$slug" main
  for f in "$@"; do put "$r" "$f" "$slug code"; done
  git -C "$r" add -A
  on "$d" -C "$r" commit -qm "feat: $slug"
  TASK_COMMIT=$(git -C "$r" rev-parse HEAD)
  put "$r" ".sparkle/completed/$slug-closeout.md" "# $slug"
  git -C "$r" add -A
  on "$d" -C "$r" commit -qm "docs: close out $slug"
  git -C "$r" checkout -q main
  on "$d" -C "$r" merge -q --no-ff --no-edit "feat/$slug"
  LANDED=$(git -C "$r" rev-parse HEAD)
}

# land_squash <repo> <slug> <date> <file>... -- the code and close-out in one commit on main
# (a squash merge). Sets LANDED.
land_squash() {
  local r="$1" slug="$2" d="$3" f; shift 3
  for f in "$@"; do put "$r" "$f" "$slug code"; done
  put "$r" ".sparkle/completed/$slug-closeout.md" "# $slug"
  git -C "$r" add -A
  on "$d" -C "$r" commit -qm "feat: $slug (#1)"
  LANDED=$(git -C "$r" rev-parse HEAD)
}

# edit <repo> <date> <subject> <file>... -- a commit on the current branch touching <file>s.
# Sets EDIT.
edit() {
  local r="$1" d="$2" s="$3" f; shift 3
  for f in "$@"; do put "$r" "$f" "edit $s"; done
  git -C "$r" add -A
  on "$d" -C "$r" commit -qm "$s"
  EDIT=$(git -C "$r" rev-parse HEAD)
}

# Merged 2026-10-01, so the default 14-day window runs 2026-10-01..2026-10-15.
M=2026-10-01
LATE=2026-11-01

# --- usage (exit 2) ----------------------------------------------------------

t "usage: --as-of is required"
  r=$(new_repo)
  run_og --root "$r"
  expect_exit 2
  expect_out "--as-of"

t "usage: an --as-of that is not a real date exits 2"
  run_og --root "$r" --as-of 2026-02-30
  expect_exit 2

t "usage: --days must be a whole number of at least 1"
  run_og --root "$r" --as-of "$LATE" --days 0
  expect_exit 2
  run_og --root "$r" --as-of "$LATE" --days x
  expect_exit 2

t "usage: an unknown flag exits 2"
  run_og --root "$r" --as-of "$LATE" --force
  expect_exit 2

t "usage: a --slug outside [a-z0-9-] exits 2"
  run_og --root "$r" --as-of "$LATE" --slug "../x"
  expect_exit 2

t "unreadable repo: a folder that is not a git repository exits 2"
  d=$(mktemp -d "$TEST_TMP/plain.XXXXXX")
  run_og --root "$d" --as-of "$LATE"
  expect_exit 2

t "unreadable repo: a --ref that does not resolve exits 2"
  run_og --root "$r" --as-of "$LATE" --ref no-such-branch
  expect_exit 2

# --- clean and open ----------------------------------------------------------

t "clean: a merged task, window closed, nothing reverted or fixed"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  run_og --root "$r" --as-of "$LATE"
  expect_exit 0
  expect_out "login${TAB}clean${TAB}${LANDED:0:12} $M${TAB}"
  expect_out "2026-10-01..2026-10-15"

t "open: nothing yet, but the window has not closed by --as-of, so it is not clean"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  run_og --root "$r" --as-of 2026-10-10
  expect_exit 0
  expect_out "login${TAB}open${TAB}"
  expect_out "window closes 2026-10-15"
  expect_no_out "clean"

t "open: --as-of on the window's last day counts as closed"
  run_og --root "$r" --as-of 2026-10-15
  expect_out "login${TAB}clean${TAB}"

t "--days moves the window"
  run_og --root "$r" --as-of 2026-10-10 --days 3
  expect_out "login${TAB}clean${TAB}"
  expect_out "2026-10-01..2026-10-04"

t "not-closed: an --as-of before the task landed (--slug says so; a full run leaves it out)"
  run_og --root "$r" --as-of 2026-09-20 --slug login
  expect_out "login${TAB}not-closed${TAB}"
  run_og --root "$r" --as-of 2026-09-20
  expect_exit 0
  expect_no_out "login"

# --- reverted -----------------------------------------------------------------

t "reverted: a revert of the merge commit inside the window"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  on 2026-10-05 -C "$r" revert --no-edit -m 1 "$LANDED" >/dev/null
  rv=$(git -C "$r" rev-parse HEAD)
  run_og --root "$r" --as-of "$LATE"
  expect_exit 0
  expect_out "login${TAB}reverted${TAB}"
  expect_out "reverted by ${rv:0:12} on 2026-10-05"

t "reverted: a revert of one of the task's own branch commits"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  on 2026-10-03 -C "$r" revert --no-edit "$TASK_COMMIT" >/dev/null
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}reverted${TAB}"

t "reverted: a squash-merged task, its one commit reverted"
  r=$(new_repo)
  land_squash "$r" login "$M" src/login.sh
  on 2026-10-04 -C "$r" revert --no-edit "$LANDED" >/dev/null
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}reverted${TAB}"

t "reverted: an abbreviated id (git revert --reference) still names the task's commit"
  r=$(new_repo)
  land_squash "$r" login "$M" src/login.sh
  put "$r" other.txt "x"
  git -C "$r" add -A
  on 2026-10-04 -C "$r" commit -qm "Revert \"feat: login\"" -m "This reverts commit ${LANDED:0:9} (feat: login, 2026-10-01)."
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}reverted${TAB}"

t "reverted, window still open: the finding stands and the line says the window is open"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  on 2026-10-05 -C "$r" revert --no-edit -m 1 "$LANDED" >/dev/null
  run_og --root "$r" --as-of 2026-10-06
  expect_out "login${TAB}reverted${TAB}"
  expect_out "window open until 2026-10-15"

t "control: a revert after the window does not count"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  on 2026-10-20 -C "$r" revert --no-edit -m 1 "$LANDED" >/dev/null
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}clean${TAB}"

t "control: a revert dated after --as-of is not seen"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  on 2026-10-09 -C "$r" revert --no-edit -m 1 "$LANDED" >/dev/null
  run_og --root "$r" --as-of 2026-10-08
  expect_out "login${TAB}open${TAB}"

t "control: a revert of some other commit does not count"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  edit "$r" 2026-10-02 "feat: unrelated" docs/other.md
  on 2026-10-03 -C "$r" revert --no-edit "$EDIT" >/dev/null
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}clean${TAB}"

# --- refixed ------------------------------------------------------------------

t "refixed: a fix: commit on a task file inside the window names the commit and file"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh src/session.sh
  edit "$r" 2026-10-07 "fix: login drops the session" src/session.sh
  run_og --root "$r" --as-of "$LATE"
  expect_exit 0
  expect_out "login${TAB}refixed${TAB}"
  expect_out "${EDIT:0:12} on 2026-10-07"
  expect_out "src/session.sh"
  expect_no_out "src/login.sh"

t "refixed: fix(scope)!: counts"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  edit "$r" 2026-10-07 "fix(auth)!: token check" src/login.sh
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}refixed${TAB}"

t "refixed: the type is case-insensitive (Fix:)"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  edit "$r" 2026-10-07 "Fix: token check" src/login.sh
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}refixed${TAB}"

t "refixed: hotfix: counts"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  edit "$r" 2026-10-07 "hotfix: token check" src/login.sh
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}refixed${TAB}"

t "reverted and refixed: both findings on one line"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh src/session.sh
  on 2026-10-02 -C "$r" revert --no-edit "$TASK_COMMIT" >/dev/null
  edit "$r" 2026-10-03 "fix: session, again" src/session.sh
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}reverted,refixed${TAB}"

t "control: a fix commit on other files does not count"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  edit "$r" 2026-10-07 "fix: billing" src/billing.sh
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}clean${TAB}"

t "control: a feat: commit on a task file does not count"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  edit "$r" 2026-10-07 "feat: more login" src/login.sh
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}clean${TAB}"

t "control: a subject that only starts with fix (fixture:) does not count"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  edit "$r" 2026-10-07 "fixture: login data" src/login.sh
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}clean${TAB}"

t "control: a fix commit on a task file after the window does not count"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  edit "$r" 2026-10-16 "fix: token check" src/login.sh
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}clean${TAB}"

t "control: a fix commit dated before the merge (a side branch merged later) does not count"
  r=$(new_repo)
  git -C "$r" checkout -q -b side main
  edit "$r" 2026-09-25 "fix: early" src/login.sh
  git -C "$r" checkout -q main
  land_merge "$r" login "$M" src/login.sh
  on 2026-10-02 -C "$r" merge -q --no-edit -X ours side
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}clean${TAB}"

t "control: the task's own fix: commit is not a later fix"
  r=$(new_repo)
  git -C "$r" checkout -q -b feat/login main
  edit "$r" "$M" "fix: login" src/login.sh
  put "$r" .sparkle/completed/login-closeout.md "# login"
  git -C "$r" add -A
  on "$M" -C "$r" commit -qm "docs: close out login"
  git -C "$r" checkout -q main
  on "$M" -C "$r" merge -q --no-ff --no-edit feat/login
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}clean${TAB}"

t "control: a fix commit touching only the task's .sparkle/ files does not count"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  edit "$r" 2026-10-07 "fix: close-out typo" .sparkle/completed/login-closeout.md
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}clean${TAB}"

# --- unknown, not-closed, which tasks ------------------------------------------

t "unknown: the commit that landed the close-out changes nothing outside .sparkle/"
  r=$(new_repo)
  edit "$r" 2026-09-28 "feat: login code" src/login.sh
  edit "$r" "$M" "docs: close out login" .sparkle/completed/login-closeout.md
  edit "$r" 2026-10-07 "fix: token check" src/login.sh
  run_og --root "$r" --as-of "$LATE"
  expect_exit 0
  expect_out "login${TAB}unknown${TAB}"
  expect_no_out "clean"

t "not-closed: --slug for a task with no close-out on the ref"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  run_og --root "$r" --as-of "$LATE" --slug signup
  expect_exit 0
  expect_out "signup${TAB}not-closed${TAB}-${TAB}"

t "--slug reports that one task only"
  edit "$r" 2026-10-02 "feat: x" src/x.sh
  land_merge "$r" signup 2026-10-03 src/signup.sh
  run_og --root "$r" --as-of "$LATE" --slug signup
  expect_out "signup${TAB}clean${TAB}"
  expect_no_out "login"

t "every closed task gets one line, and a phase close-out is not a task"
  put "$r" .sparkle/completed/login-phase1-closeout.md "# phase 1"
  git -C "$r" add -A
  on 2026-10-04 -C "$r" commit -qm "docs: phase close-out"
  run_og --root "$r" --as-of "$LATE"
  expect_out "login${TAB}clean${TAB}"
  expect_out "signup${TAB}clean${TAB}"
  expect_no_out "login-phase1"

t "--ref reads another branch, not HEAD"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh
  git -C "$r" checkout -q -b elsewhere "$LANDED^1"
  run_og --root "$r" --as-of "$LATE"
  expect_no_out "login"
  run_og --root "$r" --as-of "$LATE" --ref main
  expect_out "login${TAB}clean${TAB}"

# --- CR-5 (bug hunt 2026-11-13): no newline in an `awk -v` value ----------------------------------
# BSD awk (macOS) stops with "newline in string" on `awk -v files="a<newline>b"`, so a task with two
# or more files silently got no `refixed` finding. This awk stands in for it: it refuses a -v value
# that holds a newline, and otherwise runs the real awk.

t "CR-5: refixed still finds a fix on a two-file task when awk refuses a newline in a -v value"
  shim=$(mktemp -d "$TEST_TMP/awkshim.XXXXXX")
  real_awk=$(command -v awk)
  cat > "$shim/awk" <<SHIM
#!/usr/bin/env bash
prev=""
for a in "\$@"; do
  if [ "\$prev" = "-v" ]; then
    case "\$a" in *\$'\n'*) echo "awk: newline in string \${a%%=*}" >&2; exit 2 ;; esac
  fi
  prev="\$a"
done
exec "$real_awk" "\$@"
SHIM
  chmod +x "$shim/awk"
  r=$(new_repo)
  land_merge "$r" login "$M" src/login.sh src/session.sh
  edit "$r" 2026-10-07 "fix: login drops the session" src/session.sh
  OUTPUT=$(PATH="$shim:$PATH" bash "$OG" --root "$r" --as-of "$LATE" 2>&1)
  STATUS=$?
  expect_exit 0
  expect_out "login${TAB}refixed${TAB}"
  expect_out "src/session.sh"
