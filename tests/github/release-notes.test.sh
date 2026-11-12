#!/usr/bin/env bash
# Tests for .github/scripts/release-notes.sh, which drafts a CHANGELOG release section from the
# pull requests merged between two refs: the merge commits' PR numbers, each PR's `## Intent`
# paragraph(s), sorted by the title's Conventional Commits prefix.
#
# Nothing here reaches GitHub. `gh` is a stub first on PATH. It logs each call to GH_LOG, and
# answers `pr view <n> --json body,title --jq '.title'` (or '.body') from $GH_DIR/pr-<n>.title
# and pr-<n>.body; a PR with no files there is one gh cannot read (a message on stderr, exit 1).
# Each case has a control beside it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
NOTES="$REPO_ROOT/.github/scripts/release-notes.sh"

GH_STUB=$(mktemp -d "$TEST_TMP/ghstub.XXXXXX")
GH_DIR=$(mktemp -d "$TEST_TMP/ghdata.XXXXXX")
GH_LOG="$TEST_TMP/gh.log"
cat > "$GH_STUB/gh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$GH_LOG"
[ "$1 $2" = "pr view" ] || { echo "stub gh: unexpected call: $*" >&2; exit 2; }
n="$3"
[ -f "$GH_DIR/pr-$n.title" ] || { echo "GraphQL: Could not resolve to a PullRequest with the number of $n." >&2; exit 1; }
case "$*" in
  *"--jq .title"*|*"--jq '.title'"*) cat "$GH_DIR/pr-$n.title" ;;
  *"--jq .body"*|*"--jq '.body'"*) cat "$GH_DIR/pr-$n.body" ;;
  *) echo "stub gh: expected --jq .title or .body: $*" >&2; exit 2 ;;
esac
STUB
chmod +x "$GH_STUB/gh"

# The stub must be the gh the script finds, or a case would act on a real repository. A PATH
# entry written C:/... splits at its colon and is never searched, so check, and stop the file
# before any case runs. GH_TOKEN and GH_REPO below are fake either way.
if [ "$(PATH="$GH_STUB:$PATH" command -v gh)" != "$GH_STUB/gh" ]; then
  t "setup: the stub gh is first on PATH"
  _no "PATH=\"$GH_STUB:\$PATH\" finds $(PATH="$GH_STUB:$PATH" command -v gh), not the stub — stopping before anything calls gh"
  exit 1
fi

# pr <n> <title> <body> -- what the stub answers for PR <n>.
pr() { printf '%s\n' "$2" > "$GH_DIR/pr-$1.title"; printf '%s\n' "$3" > "$GH_DIR/pr-$1.body"; }

# merge_pr <repo> <n> -- a branch with one commit, merged with the subject GitHub gives it.
merge_pr() {
  git -C "$1" checkout -q -b "pr$2"
  printf '%s\n' "$2" > "$1/f$2.txt"
  git -C "$1" add -A
  git -C "$1" commit -qm "work for $2"
  git -C "$1" checkout -q main
  git -C "$1" merge -q --no-ff -m "Merge pull request #$2 from o/pr$2" "pr$2"
}

# The repo: a baseline tagged v1.0.0, then PRs 11 to 16 merged in that order, and a local merge.
P=$(mk_repo notes)
git -C "$P" branch -qM main
git -C "$P" tag v1.0.0
merge_pr "$P" 11
merge_pr "$P" 12
merge_pr "$P" 13
merge_pr "$P" 14
merge_pr "$P" 15
git -C "$P" checkout -q -b local-work
printf 'x\n' > "$P/local.txt"; git -C "$P" add -A; git -C "$P" commit -qm "local work"
git -C "$P" checkout -q main
git -C "$P" merge -q --no-ff -m "merge: local-work (no PR)" local-work
merge_pr "$P" 16
git -C "$P" tag v1.1.0

pr 11 'feat(scout): split a request into tasks' '## Intent

Scout now splits a big request into session-sized tasks.
A human approves the split.

## Story

- 🎯 **Goal** — not part of the release note'
pr 12 'fix: the gate counts a detached HEAD' "$(printf '## Intent\r\n\r\nA commit on a detached HEAD is now checked.\r\n\r\n## Verification\r\n\r\n- done')"
pr 13 'refactor: one reader for the config' '## Intent

The config is read in one place.'
pr 14 'Some title with no prefix' '## Intent

Something with no Conventional Commits prefix.'
pr 15 'docs: explain the plan view' '## Story

Only a story, no intent heading.'
pr 16 'feat!: a breaking thing' '## Intent

Breaks the old flag.'

# rn <args>... -- run the script from the repo, with the stub gh first on PATH. Stdout and stderr
# are kept apart: OUTPUT is stdout (the draft), ERR is stderr (the notes).
rn() {
  : > "$GH_LOG"
  OUTPUT=$(cd "$P" && GH_LOG="$GH_LOG" GH_DIR="$GH_DIR" GH_TOKEN=sparkle-test-not-a-token GH_REPO=sparkle-test.invalid/none \
    PATH="$GH_STUB:$PATH" bash "$NOTES" "$@" 2> "$TEST_TMP/rn.err")
  STATUS=$?
  ERR=$(cat "$TEST_TMP/rn.err")
}

expect_err() {
  case "$ERR" in *"$1"*) _ok ;; *) _no "expected stderr to contain: $1" "$ERR" ;; esac
}

t "the stub is the gh that runs: the script's gh calls land in the stub's log"
  rn v1.0.0 v1.1.0
  expect_exit 0
  if grep -qF -- "pr view 11 --json body,title" "$GH_LOG"; then _ok; else _no "the stub's log has no call for PR 11" "$(cat "$GH_LOG")"; fi

t "heading: the version comes from the tag and the date from its commit"
  rn v1.0.0 v1.1.0
  expect_out "## [1.1.0] - $(git -C "$P" log -1 --format=%cs v1.1.0)"

t "an explicit version beats the tag's"
  rn v1.0.0 v1.1.0 9.9.9
  expect_out "## [9.9.9] - "

t "a ref that is not a tag gets the literal x.y.z heading"
  rn v1.0.0
  expect_out "## [x.y.z] - "

t "feat goes to Added, with its Intent paragraphs joined and the scope and prefix dropped"
  rn v1.0.0 v1.1.0
  expect_out "### Added"
  expect_out "- **split a request into tasks.** Scout now splits a big request into session-sized tasks. A human approves the split. (#11)"

t "fix goes to Fixed, and a body with CRLF line endings is read cleanly"
  rn v1.0.0 v1.1.0
  expect_out "### Fixed"
  expect_out "- **the gate counts a detached HEAD.** A commit on a detached HEAD is now checked. (#12)"
  case "$OUTPUT" in *$'\r'*) _no "a carriage return reached the output" ;; *) _ok ;; esac

t "refactor goes to Changed"
  rn v1.0.0 v1.1.0
  expect_out "### Changed"
  expect_out "- **one reader for the config.** The config is read in one place. (#13)"

t "the Story is not in the entry: only the Intent is"
  rn v1.0.0 v1.1.0
  expect_no_out "not part of the release note"

t "a breaking prefix (feat!) still sorts by its type"
  rn v1.0.0 v1.1.0
  expect_out "- **a breaking thing.** Breaks the old flag. (#16)"

t "a title with no prefix goes to To sort, with its Intent"
  rn v1.0.0 v1.1.0
  expect_out "### To sort"
  expect_out "- **Some title with no prefix.** Something with no Conventional Commits prefix. (#14)"

t "a PR with no Intent section goes to To sort and says so"
  rn v1.0.0 v1.1.0
  expect_out "- **explain the plan view.** (#15, no Intent section in the PR body)"
  expect_no_out "Only a story"

t "Removed is never written"
  rn v1.0.0 v1.1.0
  expect_no_out "### Removed"

t "a local merge with no PR number is named on stderr and never sent to gh"
  rn v1.0.0 v1.1.0
  expect_err "left out, no PR number: merge: local-work (no PR)"
  if grep -qF -- "local" "$GH_LOG"; then _no "gh was asked about the local merge" "$(cat "$GH_LOG")"; else _ok; fi

t "a PR gh cannot read is listed under To sort, and the exit is 1"
  rm -f "$GH_DIR/pr-12.title"
  rn v1.0.0 v1.1.0
  expect_exit 1
  expect_err "gh could not read PR #12"
  expect_out "- PR #12 could not be read (#12)"

t "control: when every PR can be read, the exit is 0 and nothing is under To sort for a read failure"
  pr 12 'fix: b' '## Intent

B.'
  for n in 15 16; do pr "$n" 'fix: b' '## Intent

B.'; done
  rn v1.0.0 v1.1.0
  expect_exit 0
  expect_no_out "could not be read"

t "only the PRs between the two refs are listed"
  rn v1.0.0 v1.1.0
  git -C "$P" checkout -q main
  rn v1.0.0 HEAD~1
  expect_no_out "(#16)"
  expect_out "(#15)"

t "an empty range prints just the heading and exits 0"
  rn v1.1.0 v1.1.0
  expect_exit 0
  expect_out "## [1.1.0] - "
  expect_no_out "###"

t "a bad ref is a usage error, and gh is not called"
  rn v0.0.0-nope v1.1.0
  expect_exit 2
  expect_err "not a ref: v0.0.0-nope"
  [ ! -s "$GH_LOG" ] && _ok || _no "gh was called for a bad ref" "$(cat "$GH_LOG")"

t "no arguments is a usage error"
  rn
  expect_exit 2
  expect_err "usage: release-notes.sh"
