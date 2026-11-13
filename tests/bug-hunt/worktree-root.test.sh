#!/usr/bin/env bash
# Repro case for scripts/worktree-root.sh in a git submodule. Found by the 2026-11-13 bug hunt;
# not fixed yet. Gated by bug_gate (tests/bug-hunt/gate.sh). Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh bug-hunt

. "$(dirname "$0")/gate.sh"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
WTROOT="$ROOT/scripts/worktree-root.sh"

# host_with_submodules -- a host repo with two submodules, vendor/lib-a and vendor/lib-b. Prints the host.
host_with_submodules() {
  local d
  d=$(mktemp -d "${TMPDIR:-/tmp}/wtroot.XXXXXX")
  for n in lib-a lib-b; do
    git init -q "$d/$n"; git -C "$d/$n" -c user.email=t@t -c user.name=t commit -q --allow-empty -m "$n"
  done
  git init -q "$d/host"
  git -C "$d/host" -c protocol.file.allow=always submodule -q add "$d/lib-a" vendor/lib-a >/dev/null 2>&1
  git -C "$d/host" -c protocol.file.allow=always submodule -q add "$d/lib-b" vendor/lib-b >/dev/null 2>&1
  printf '%s' "$d/host"
}

t "control: a plain repo's default root is ~/sparkle-wt/<its folder name>"
  RC=$(mk_repo)
  OUTPUT=$(HOME=/h bash "$WTROOT" "$RC" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "/h/sparkle-wt/$(basename "$RC" | tr '[:upper:]' '[:lower:]' | sed -e 's/[^a-z0-9][^a-z0-9]*/-/g' -e 's/^-//' -e 's/-$//')"

# ---------------------------------------------------------------------------------------------
# BUG-305  scripts/worktree-root.sh, MAIN=$(dirname "$COMMON") (line ~48)
#
# The main checkout is taken to be the parent of git's common dir. In a submodule the common dir
# is <host>/.git/modules/<path>, so MAIN is <host>/.git/modules/vendor: every submodule under
# vendor/ gets the slug `vendor` and the same default root, and the submodule's own
# .sparkle/.local/worktree_root override and .sparkle/sparkle-config.md are never read (the
# answer's source is `default`). The same holds for a repo made with --separate-git-dir.
# ---------------------------------------------------------------------------------------------
t "BUG-305: two submodules get different default roots, and a submodule's override is read"
  if bug_gate "BUG-305"; then
    H=$(host_with_submodules)
    a=$(HOME=/h bash "$WTROOT" "$H/vendor/lib-a" 2>&1)
    b=$(HOME=/h bash "$WTROOT" "$H/vendor/lib-b" 2>&1)
    STATUS=0; OUTPUT="$a | $b"
    [ "$a" = /h/sparkle-wt/lib-a ] && [ "$b" = /h/sparkle-wt/lib-b ] && _ok \
      || _no "each submodule's default root is named for its own folder" "$OUTPUT"
    mkdir -p "$H/vendor/lib-a/.sparkle/.local"; printf '/custom/wt\n' > "$H/vendor/lib-a/.sparkle/.local/worktree_root"
    OUTPUT=$(HOME=/h bash "$WTROOT" "$H/vendor/lib-a" 2>&1); STATUS=$?
    expect_out "/custom/wt"
  fi
