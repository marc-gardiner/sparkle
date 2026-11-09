#!/usr/bin/env bash
# Lists line-number citations in lasting docs (ROADMAP.md Phase 82). A doc that points at
# `path:N` goes stale as soon as anyone adds or removes a line above N, and nothing says so: a
# hand check once found 10 of 28 such citations in ROADMAP.md pointing at the wrong line. A doc
# that names the file plus a function, heading or section survives edits, and the name can be
# searched for. So lasting docs name things, and this check lists every line number they carry.
#
# A line number is still fine where it is read at once and then thrown away: a review finding
# (Phase 82's citation-guard.sh --anchors checks those) or a link pinned to a commit
# (https://github.com/<owner>/<repo>/blob/<sha>/path#L12), which is not a citation here.
#
# A citation is what scripts/lib/citations.awk reads: a bare `path:N` or `path:N-M`, path from the
# repo root, its first segment a file or folder at the root. Read its header for exactly what
# counts. A URL is not one.
#
# Usage:
#   line-cite-check.sh [--repo <dir>] [<path>...]
#     --repo <dir>   the repo to read (default: the one the current directory is in)
#     <path>         files or folders to read, from the repo root (this repo runs it over
#                    ROADMAP.md and docs). Default, the lasting docs of a project:
#                      every README* file, docs/, and .sparkle/product.md, standards.md,
#                      architecture.md, technology.md, quality.md and roadmap/
#
# NEVER READ, even when named: any CHANGELOG.md; .sparkle/completed/, .sparkle/reflection/,
# .sparkle/tasks/ and .sparkle/research/ (records of a past state, or short-lived output, where a
# line number says what was true then); node_modules/ and vendor/ (someone else's docs).
# Tracked and untracked (not ignored) files are read, so a doc a change adds is read too.
#
# Advisory: /sparkle:doctor prints the list (C19) and nothing blocks on it, so there is no
# override flag and nothing to override.
# Exit 0 = no line citation, 1 = line citations found, 2 = usage/error.

set -uo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
die() { printf 'line-cite-check: %s\n' "$1" >&2; exit 2; }

REPO=""
PATHS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --repo) [ $# -ge 2 ] || die "--repo needs a directory"; REPO="$2"; shift 2 ;;
    --) shift; PATHS+=("$@"); break ;;
    -*) die "unknown flag '$1' -- this check is advisory and has no override flag" ;;
    *) PATHS+=("$1"); shift ;;
  esac
done

if [ -n "$REPO" ]; then
  [ -d "$REPO" ] || die "no such directory: $REPO"
  ROOT=$(git -C "$REPO" rev-parse --show-toplevel 2>/dev/null) || die "$REPO is not a git repository"
else
  ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || die "not inside a git repository"
fi
G() { git -C "$ROOT" -c core.quotepath=false "$@"; }

if [ ${#PATHS[@]} -gt 0 ]; then
  # A named path that is not there is a typo, not "no citations": say so.
  for p in "${PATHS[@]}"; do
    [ -e "$ROOT/$p" ] || die "no such file or folder in the repo: $p"
  done
  SPECS=("${PATHS[@]}")
else
  SPECS=(':(glob)**/README*' docs .sparkle/product.md .sparkle/standards.md
         .sparkle/architecture.md .sparkle/technology.md .sparkle/quality.md .sparkle/roadmap)
fi

WORK=$(mktemp -d "${TMPDIR:-/tmp}/linecite.XXXXXX") || die "cannot make a scratch folder"
trap 'rm -f "$WORK"/* 2>/dev/null; rmdir "$WORK" 2>/dev/null' EXIT

# The repo root's entries: a citation's first segment must be one (citations.awk).
G ls-files --cached --others --exclude-standard | sed 's,/.*,,' | sort -u > "$WORK/roots" \
  || die "git ls-files failed in $ROOT"

# One git grep for every line that could hold a citation; citations.awk decides which do.
# Exit 1 is "no such line anywhere", which is a pass; above it is git failing, which is not.
G grep -n -I --no-color --untracked -E '[A-Za-z0-9_.@+/-]:[0-9]' -- "${SPECS[@]}" \
  ':(exclude,glob)**/CHANGELOG.md' \
  ':(exclude).sparkle/completed' ':(exclude).sparkle/reflection' \
  ':(exclude).sparkle/tasks' ':(exclude).sparkle/research' \
  ':(exclude,glob)**/node_modules/**' ':(exclude,glob)**/vendor/**' > "$WORK/hits"
rc=$?
[ "$rc" -le 1 ] || die "git grep failed in $ROOT (exit $rc)"
awk -v roots="$WORK/roots" -f "$SCRIPT_DIR/lib/citations.awk" "$WORK/hits" > "$WORK/cites" \
  || die "could not read the citations"

awk -F'\t' '{ ref = ($4 == $5) ? $3 ":" $4 : $3 ":" $4 "-" $5
              print "  " $1 ":" $2 "  cites " ref " -- name the function, heading or section instead" }' \
  "$WORK/cites" > "$WORK/out"
FOUND=$(awk 'END { print NR }' "$WORK/out")

echo "line-cite-check: $FOUND line citation(s) in lasting docs"
cat "$WORK/out"
if [ "$FOUND" -gt 0 ]; then
  echo "VERDICT: $FOUND line citation(s) to replace"
  exit 1
fi
echo "VERDICT: no line citation"
exit 0
