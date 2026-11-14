#!/usr/bin/env bash
# Tests for scripts/show-at.sh -- the safe form of `git show <ref>:<path>`.
#
# The point of the script is what a miss leaves behind: nothing on stdout, a reason on
# stderr, a non-zero exit. `git show ... > file` leaves an empty file, and an empty config is
# indistinguishable from "nothing configured".

# shellcheck source=../lib/assert.sh
. "$ASSERT"

SHOW_AT="$(dirname "$GUARD")/show-at.sh"

# run_show <args>... -- sets STATUS, OUT (stdout only) and ERR (stderr only).
run_show() {
  local errf="$TEST_TMP/show-at.err"
  OUT=$(bash "$SHOW_AT" "$@" 2>"$errf"); STATUS=$?
  ERR=$(cat "$errf")
}

REPO=$(mk_repo)
mkdir -p "$REPO/.sparkle" "$REPO/dir with space"
printf 'universe_path: universe/x\n' > "$REPO/.sparkle/sparkle-config.md"
printf 'spaced\n' > "$REPO/dir with space/f.txt"
git -C "$REPO" add -A
git -C "$REPO" commit -qm "add config"
git -C "$REPO" branch -q feat/with-slash
git -C "$REPO" update-ref refs/remotes/origin/main HEAD
printf 'universe_path: changed\n' > "$REPO/.sparkle/sparkle-config.md"
git -C "$REPO" commit -qam "change config"

t "prints the file as it was at a ref"
  run_show -C "$REPO" HEAD~1 .sparkle/sparkle-config.md
  [ "$STATUS" = 0 ] && [ "$OUT" = "universe_path: universe/x" ] && _ok || _no "status $STATUS, out: $OUT, err: $ERR"

t "a ref with a slash (a branch or a remote-tracking ref) reads fine"
  run_show -C "$REPO" origin/main .sparkle/sparkle-config.md
  [ "$STATUS" = 0 ] && [ "$OUT" = "universe_path: universe/x" ] && _ok || _no "status $STATUS, out: $OUT, err: $ERR"
  run_show -C "$REPO" feat/with-slash .sparkle/sparkle-config.md
  [ "$STATUS" = 0 ] && [ "$OUT" = "universe_path: universe/x" ] && _ok || _no "status $STATUS, out: $OUT, err: $ERR"

t "reads from the current directory when there is no -C"
  OUT=$(cd "$REPO" && bash "$SHOW_AT" HEAD .sparkle/sparkle-config.md 2>&1); STATUS=$?
  [ "$STATUS" = 0 ] && [ "$OUT" = "universe_path: changed" ] && _ok || _no "status $STATUS, out: $OUT"

t "a path with a space is read"
  run_show -C "$REPO" HEAD "dir with space/f.txt"
  [ "$STATUS" = 0 ] && [ "$OUT" = "spaced" ] && _ok || _no "status $STATUS, out: $OUT, err: $ERR"

t "a miss on the file exits 1, writes nothing to stdout and says why"
  run_show -C "$REPO" HEAD .sparkle/no-such-file.md
  [ "$STATUS" = 1 ] && [ -z "$OUT" ] && [ -n "$ERR" ] && _ok || _no "status $STATUS, out: '$OUT', err: '$ERR'"

t "a miss on the ref exits 1, writes nothing to stdout and says why"
  run_show -C "$REPO" no-such-ref .sparkle/sparkle-config.md
  [ "$STATUS" = 1 ] && [ -z "$OUT" ] && [ -n "$ERR" ] && _ok || _no "status $STATUS, out: '$OUT', err: '$ERR'"

t "a miss leaves no file when the caller redirects into one that does not exist yet (captured, not redirected)"
  CFG=$(bash "$SHOW_AT" -C "$REPO" HEAD .sparkle/no-such-file.md 2>/dev/null) && ran=yes || ran=no
  [ "$ran" = no ] && [ -z "$CFG" ] && _ok || _no "the capture ran=$ran, got '$CFG'"

t "a directory is a miss, not a listing"
  run_show -C "$REPO" HEAD .sparkle
  [ "$STATUS" = 1 ] && [ -z "$OUT" ] && _ok || _no "status $STATUS, out: '$OUT'"

t "a directory that is not a repository is a miss"
  run_show -C "$TEST_TMP" HEAD x
  [ "$STATUS" = 1 ] && [ -z "$OUT" ] && _ok || _no "status $STATUS, out: '$OUT'"

t "usage: the wrong number of arguments exits 2"
  run_show HEAD
  expect_exit 2
  run_show -C "$REPO" HEAD a b
  expect_exit 2

t "usage: a ref that looks like a flag and a path that leaves the repo exit 2"
  run_show -C "$REPO" --all .sparkle/sparkle-config.md
  expect_exit 2
  run_show -C "$REPO" HEAD ../outside
  expect_exit 2
  run_show -C "$REPO" HEAD /etc/passwd
  expect_exit 2
