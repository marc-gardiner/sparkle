#!/usr/bin/env bash
# Prints one file as it was at a ref: the safe form of `git show <ref>:<path>`.
#
# Usage:
#   show-at.sh [-C <dir>] <ref> <path>
#     <ref>   a branch, tag, remote-tracking ref or commit id, e.g. origin/main
#     <path>  the file's path from the repo root, e.g. .sparkle/sparkle-config.md
#     -C      run in this repository (default: the current directory)
#
# Why a script and not `git show <ref>:<path> > file`:
#   * A miss writes nothing. The shell opens `> file` before git runs, so a failed `git show`
#     leaves an empty file, and a reader of that file sees "nothing configured" where the truth
#     is "could not read" (scripts/spec-gate.sh once printed `n/a` that way). Here a miss prints
#     nothing on stdout, a reason on stderr, and exits 1; capture with
#     `CFG=$(bash show-at.sh <ref> <path>) || stop`.
#   * The ref is resolved to a commit id first, so what is read is one commit, and the
#     `<id>:<path>` argument holds no `/` before its colon. Git Bash on Windows rewrites an
#     argument like `origin/main:dir/file` into a Windows path list before git sees it.
#
# Exit 0 = printed, 1 = the ref or the file is not there, 2 = usage error.

set -o pipefail

DIR="."
if [ "${1:-}" = "-C" ]; then
  [ -n "${2:-}" ] || { echo "show-at: -C requires a directory" >&2; exit 2; }
  DIR="$2"; shift 2
fi
[ $# -eq 2 ] || { echo "usage: show-at.sh [-C <dir>] <ref> <path>" >&2; exit 2; }
REF="$1"; FILE="$2"
case "$REF" in ""|-*) echo "show-at: not a ref: '$REF'" >&2; exit 2 ;; esac
case "$FILE" in ""|-*|/*|./*|../*) echo "show-at: the path is from the repo root, with no leading '/', './' or '../': '$FILE'" >&2; exit 2 ;; esac

# Enter the repository with cd, not git -C: MSYS_NO_PATHCONV (which keeps Git Bash from
# rewriting <ref>:<path>) would also stop it turning a /tmp/... directory into the Windows
# path that git needs.
cd "$DIR" 2>/dev/null || { echo "show-at: cannot enter $DIR" >&2; exit 1; }

ID=$(MSYS_NO_PATHCONV=1 git rev-parse --verify --quiet "$REF^{commit}" 2>/dev/null) \
  || { echo "show-at: cannot resolve '$REF' to a commit in $DIR" >&2; exit 1; }

# cat-file reads the object before it writes a byte, so a miss leaves stdout empty. A
# directory, which `git show` would list, is a miss here: this reads one file.
MSYS_NO_PATHCONV=1 git cat-file blob "$ID:$FILE" 2>/dev/null \
  || { echo "show-at: '$FILE' is not a file at $REF ($ID)" >&2; exit 1; }
