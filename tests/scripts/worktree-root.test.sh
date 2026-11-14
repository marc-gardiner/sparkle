#!/usr/bin/env bash
# Tests for scripts/worktree-root.sh -- the one place that says where a project's
# worktrees live. Order: a person's override in .sparkle/.local/worktree_root wins,
# then the shared worktree_root key in sparkle-config.md, then the built-in default.
#
# Real throwaway repos, no mocking, same convention as worktree-setup.test.sh.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

WROOT="$WORKTREE_ROOT_SH"
export HOME="$TEST_TMP/home"
mkdir -p "$HOME"

run_root() {
  OUTPUT=$(bash "$WROOT" "$@" 2>&1)
  STATUS=$?
}

# A repo whose directory name needs the slug rules: upper case, an underscore and a dot.
mk_named_repo() {
  local d="$TEST_TMP/My_Repo.v2-$1"
  mkdir -p "$d"
  _init_repo "$d"
  : > "$d/.baseline"
  git -C "$d" add -A >/dev/null
  git -C "$d" commit -qm "baseline" >/dev/null || return 1
  printf '%s' "$d"
}

write_shared() { # <repo> <value-line-as-written>
  mkdir -p "$1/.sparkle"
  printf '## Git & Branching (v2)\n\n```yaml\nmetadata_branch: main\nworktree_root: %s\n```\n' "$2" > "$1/.sparkle/sparkle-config.md"
}

write_override() { # <repo> <file-content>
  mkdir -p "$1/.sparkle/.local"
  printf '%s' "$2" > "$1/.sparkle/.local/worktree_root"
}

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: no arguments exits 2"
  run_root
  expect_exit 2
  expect_out "usage"

t "usage: too many arguments exits 2"
  repo=$(mk_named_repo usage)
  run_root "$repo" main extra
  expect_exit 2
  expect_out "usage"

t "usage: a directory that is not a repository exits 2"
  mkdir -p "$TEST_TMP/not-a-repo"
  run_root "$TEST_TMP/not-a-repo"
  expect_exit 2
  expect_out "not a git repository"

# ---------------------------------------------------------------------------
# Default: no override, no shared key
# ---------------------------------------------------------------------------

t "default: no config and no override gives ~/sparkle-wt/<repo-slug> with the slug filled in"
  repo=$(mk_named_repo default)
  run_root "$repo"
  expect_exit 0
  [ "$OUTPUT" = "$HOME/sparkle-wt/my-repo-v2-default" ] && _ok || _no "got: $OUTPUT"

t "default: --source says default"
  run_root --source "$repo"
  expect_exit 0
  [ "$OUTPUT" = "default" ] && _ok || _no "got: $OUTPUT"

t "default: a config file with no worktree_root key still gives the default"
  mkdir -p "$repo/.sparkle"
  printf '## Sparkle\n\n- **Sparkle Version**: 1\n' > "$repo/.sparkle/sparkle-config.md"
  run_root --source "$repo"
  [ "$OUTPUT" = "default" ] && _ok || _no "got: $OUTPUT"

t "default: an empty worktree_root key falls through to the default"
  write_shared "$repo" ""
  run_root --source "$repo"
  [ "$OUTPUT" = "default" ] && _ok || _no "got: $OUTPUT"

# ---------------------------------------------------------------------------
# Shared key
# ---------------------------------------------------------------------------

t "shared: the generic ~/sparkle-wt/<repo-slug>/ is made personal at read time, trailing slash gone"
  repo=$(mk_named_repo shared)
  # shellcheck disable=SC2088  # a literal "~": the script expands it
  write_shared "$repo" '~/sparkle-wt/<repo-slug>/'
  run_root "$repo"
  [ "$OUTPUT" = "$HOME/sparkle-wt/my-repo-v2-shared" ] && _ok || _no "got: $OUTPUT"

t "shared: --source says shared"
  run_root --source "$repo"
  [ "$OUTPUT" = "shared" ] && _ok || _no "got: $OUTPUT"

t "shared: an absolute value and a trailing comment are read as written"
  write_shared "$repo" '/srv/trees   # where the team keeps them'
  run_root "$repo"
  [ "$OUTPUT" = "/srv/trees" ] && _ok || _no "got: $OUTPUT"

t "shared: a quoted value loses its quotes"
  write_shared "$repo" '"/srv/quoted/"'
  run_root "$repo"
  [ "$OUTPUT" = "/srv/quoted" ] && _ok || _no "got: $OUTPUT"

t "shared: a relative value is printed as written"
  write_shared "$repo" '../trees'
  run_root "$repo"
  [ "$OUTPUT" = "../trees" ] && _ok || _no "got: $OUTPUT"

t "shared: a CRLF config file leaves no carriage return in the path"
  printf 'worktree_root: /srv/crlf\r\n' > "$repo/.sparkle/sparkle-config.md"
  run_root "$repo"
  [ "$OUTPUT" = "/srv/crlf" ] && _ok || _no "got: $OUTPUT"

t "shared: given a branch, the key is read from that branch, not the working tree"
  repo=$(mk_named_repo branch)
  branch=$(git -C "$repo" rev-parse --abbrev-ref HEAD)
  write_shared "$repo" '/srv/on-the-branch'
  git -C "$repo" add -A
  git -C "$repo" commit -qm "config"
  write_shared "$repo" '/srv/edited-in-the-tree'
  run_root "$repo" "$branch"
  [ "$OUTPUT" = "/srv/on-the-branch" ] && _ok || _no "got: $OUTPUT"

t "shared: given a branch with no config, the default answers (the working tree is not read)"
  repo=$(mk_named_repo nobranchcfg)
  branch=$(git -C "$repo" rev-parse --abbrev-ref HEAD)
  write_shared "$repo" '/srv/untracked'
  run_root --source "$repo" "$branch"
  [ "$OUTPUT" = "default" ] && _ok || _no "got: $OUTPUT"

# ---------------------------------------------------------------------------
# Override
# ---------------------------------------------------------------------------

t "override: wins over the shared key"
  repo=$(mk_named_repo override)
  write_shared "$repo" '/srv/shared'
  write_override "$repo" '/home/me/my-trees
'
  run_root "$repo"
  [ "$OUTPUT" = "/home/me/my-trees" ] && _ok || _no "got: $OUTPUT"

t "override: --source says override"
  run_root --source "$repo"
  [ "$OUTPUT" = "override" ] && _ok || _no "got: $OUTPUT"

t "override: wins over the shared key when that is read from a branch"
  branch=$(git -C "$repo" rev-parse --abbrev-ref HEAD)
  git -C "$repo" add .sparkle/sparkle-config.md
  git -C "$repo" commit -qm "config"
  run_root "$repo" "$branch"
  [ "$OUTPUT" = "/home/me/my-trees" ] && _ok || _no "got: $OUTPUT"

t "override: ~ and <repo-slug> are expanded like the shared value"
  # shellcheck disable=SC2088  # a literal "~": the script expands it
  write_override "$repo" '~/mine/<repo-slug>/
'
  run_root "$repo"
  [ "$OUTPUT" = "$HOME/mine/my-repo-v2-override" ] && _ok || _no "got: $OUTPUT"

t "override: blank lines, # lines and CRLF are skipped; the first real line is the value"
  printf '\r\n# my own spot\r\n/home/me/crlf\r\n/home/me/second\r\n' > "$repo/.sparkle/.local/worktree_root"
  run_root "$repo"
  [ "$OUTPUT" = "/home/me/crlf" ] && _ok || _no "got: $OUTPUT"

t "override: a file with only blanks and comments falls through to the shared key"
  write_override "$repo" '
# nothing chosen yet
'
  run_root --source "$repo"
  [ "$OUTPUT" = "shared" ] && _ok || _no "got: $OUTPUT"

t "override: found from a linked worktree, which has no .sparkle/.local of its own"
  repo=$(mk_named_repo linked)
  write_override "$repo" '/home/me/from-main
'
  git -C "$repo" worktree add -q -b feat/x "$TEST_TMP/linked-wt" >/dev/null 2>&1
  run_root "$TEST_TMP/linked-wt"
  [ "$OUTPUT" = "/home/me/from-main" ] && _ok || _no "got: $OUTPUT"

t "override: the slug comes from the main checkout's name, not the worktree's"
  write_override "$repo" '/w/<repo-slug>
'
  run_root "$TEST_TMP/linked-wt"
  [ "$OUTPUT" = "/w/my-repo-v2-linked" ] && _ok || _no "got: $OUTPUT"

# BUG-305: the main checkout is what `git worktree list` names first, not the parent of git's
# common dir. In a submodule that parent is <host>/.git/modules/vendor, so two submodules shared
# a slug and neither one's own override or config was read.
host_with_submodules() {
  local d
  d=$(mktemp -d "$TEST_TMP/subhost.XXXXXX")
  for n in lib-a lib-b; do
    git init -q "$d/$n"; git -C "$d/$n" -c user.email=t@t -c user.name=t commit -q --allow-empty -m "$n"
  done
  git init -q "$d/host"
  git -C "$d/host" -c protocol.file.allow=always submodule -q add "$d/lib-a" vendor/lib-a >/dev/null 2>&1
  git -C "$d/host" -c protocol.file.allow=always submodule -q add "$d/lib-b" vendor/lib-b >/dev/null 2>&1
  printf '%s' "$d/host"
}

t "submodule: two submodules get their own default roots, named for their own folders"
  host=$(host_with_submodules)
  run_root "$host/vendor/lib-a"
  [ "$OUTPUT" = "$HOME/sparkle-wt/lib-a" ] && _ok || _no "lib-a got: $OUTPUT"
  run_root "$host/vendor/lib-b"
  [ "$OUTPUT" = "$HOME/sparkle-wt/lib-b" ] && _ok || _no "lib-b got: $OUTPUT"

t "submodule: the submodule's own override is read"
  write_override "$host/vendor/lib-a" '/custom/wt
'
  run_root "$host/vendor/lib-a"
  [ "$OUTPUT" = "/custom/wt" ] && _ok || _no "got: $OUTPUT"

t "separate git dir: the working folder's name is the slug"
  sep="$TEST_TMP/sep-work"; mkdir -p "$sep"
  git init -q --separate-git-dir "$TEST_TMP/sep-gitdir" "$sep" >/dev/null 2>&1
  run_root "$sep"
  [ "$OUTPUT" = "$HOME/sparkle-wt/sep-work" ] && _ok || _no "got: $OUTPUT"

# A metadata branch with a slash in its name: under Git Bash `team/dev:path` is rewritten as a
# Windows path list before git sees it, so the shared config on it was never read.
t "metadata branch: a slashed branch name still gives its shared worktree_root"
  repo=$(mk_named_repo slashmeta)
  git -C "$repo" checkout -q -b team/dev
  write_shared "$repo" '/from/team-dev'
  git -C "$repo" add -A >/dev/null
  git -C "$repo" commit -qm "config" >/dev/null
  git -C "$repo" checkout -q -
  rm -f "$repo/.sparkle/sparkle-config.md"
  run_root "$repo" team/dev
  [ "$OUTPUT" = "/from/team-dev" ] && _ok || _no "got: $OUTPUT"

t "submodule: found from a linked worktree of the submodule, the override still comes from its checkout"
  git -C "$host/vendor/lib-a" worktree add -q -b feat/y "$TEST_TMP/sub-linked" >/dev/null 2>&1
  run_root "$TEST_TMP/sub-linked"
  [ "$OUTPUT" = "/custom/wt" ] && _ok || _no "got: $OUTPUT"
