#!/usr/bin/env bash
# Drafts a CHANGELOG.md release section from the pull requests merged between two refs. A tool
# for developing Sparkle, so it lives beside release-tag.sh and is run by hand at release time
# (CLAUDE.md § Updating the Plugin): the person releasing pastes its output into CHANGELOG.md and
# edits it. Nothing runs it on its own, and it writes no file.
#
# It lists the merge commits in <from>..<to> (`git log --merges`), takes each PR number from the
# subject ("Merge pull request #N from ..."), reads the PR with `gh pr view <n> --json body,title`,
# and uses the paragraph(s) under its `## Intent` heading (context/pr-conventions.md § The PR body) as the
# entry. The PR title's Conventional Commits prefix sorts the entry: feat is Added, fix is Fixed,
# refactor, perf, docs, chore, test, build, ci and style are Changed. Removed is never guessed,
# and an entry with no prefix, an unknown one, no Intent, or a PR gh could not read goes under
# "To sort" for the person to place. A merge whose subject has no PR number (a local merge) is
# named on stderr and left out.
#
# Usage, from the repository root:  release-notes.sh <from> [<to>] [<version>]
#   <from>     a tag or ref, exclusive (the previous release, e.g. v20.0.1)
#   <to>       a tag or ref, inclusive (default HEAD)
#   <version>  the x.y.z for the heading; default: <to> without its leading v when <to> is a
#              vX.Y.Z tag, otherwise the literal x.y.z
# The heading date is <to>'s commit date.
# Exit 0 = drafted; 1 = drafted, but gh could not read at least one PR (it sits under To sort);
# 2 = usage/error (bad ref, no gh, no git).

set -uo pipefail

die() { printf 'release-notes: %s\n' "$1" >&2; exit 2; }

[ $# -ge 1 ] && [ $# -le 3 ] || die "usage: release-notes.sh <from> [<to>] [<version>]"
FROM="$1"; TO="${2:-HEAD}"; VERSION="${3:-}"
command -v git > /dev/null 2>&1 || die "git not found"
command -v gh > /dev/null 2>&1 || die "gh not found"
git rev-parse --verify --quiet "$FROM^{commit}" > /dev/null || die "not a ref: $FROM"
git rev-parse --verify --quiet "$TO^{commit}" > /dev/null || die "not a ref: $TO"
if [ -z "$VERSION" ]; then
  if [[ "$TO" =~ ^v([0-9]+\.[0-9]+\.[0-9]+)$ ]]; then VERSION="${BASH_REMATCH[1]}"; else VERSION="x.y.z"; fi
fi
DATE=$(git log -1 --format=%cs "$TO") || die "cannot read the date of $TO"

# intent_of -- the Intent section of a PR body on stdin as one line: the paragraphs under the
# `## Intent` heading, up to the next heading, joined with a space. Empty when there is none.
intent_of() {
  tr -d '\r' | awk '
    /^#+[ \t]/ { if (on) exit; if ($0 ~ /^##[ \t]+Intent[ \t]*$/) on = 1; next }
    on { gsub(/^[ \t]+|[ \t]+$/, ""); if ($0 != "") out = (out == "" ? $0 : out " " $0) }
    END { print out }'
}

SEC_Added=""; SEC_Changed=""; SEC_Fixed=""; SEC_Sort=""
NPR=0; UNREAD=0
NL=$'\n'

while IFS=$'\t' read -r _ subject; do
  if ! [[ "$subject" =~ ^Merge\ pull\ request\ \#([0-9]+)\  ]]; then
    printf 'release-notes: left out, no PR number: %s\n' "$subject" >&2
    continue
  fi
  n="${BASH_REMATCH[1]}"
  NPR=$((NPR + 1))
  title=""; body=""
  if ! title=$(gh pr view "$n" --json body,title --jq '.title' 2> /dev/null) \
    || ! body=$(gh pr view "$n" --json body,title --jq '.body' 2> /dev/null); then
    printf 'release-notes: gh could not read PR #%s\n' "$n" >&2
    UNREAD=$((UNREAD + 1))
    SEC_Sort="$SEC_Sort- PR #$n could not be read (#$n)$NL"
    continue
  fi
  title=$(printf '%s' "$title" | tr -d '\r')
  intent=$(printf '%s\n' "$body" | intent_of)
  sec=Sort; text="$title"
  if [[ "$title" =~ ^([a-z]+)(\([^\)]*\))?\!?:\ (.*)$ ]]; then
    text="${BASH_REMATCH[3]}"
    case "${BASH_REMATCH[1]}" in
      feat) sec=Added ;;
      fix) sec=Fixed ;;
      refactor|perf|docs|chore|test|build|ci|style) sec=Changed ;;
    esac
  fi
  if [ -n "$intent" ]; then
    entry="- **$text.** $intent (#$n)"
  else
    entry="- **$text.** (#$n, no Intent section in the PR body)"; sec=Sort
  fi
  case "$sec" in
    Added) SEC_Added="$SEC_Added$entry$NL" ;;
    Changed) SEC_Changed="$SEC_Changed$entry$NL" ;;
    Fixed) SEC_Fixed="$SEC_Fixed$entry$NL" ;;
    *) SEC_Sort="$SEC_Sort$entry$NL" ;;
  esac
done < <(git log "$FROM..$TO" --merges --reverse --format='%H%x09%s')

printf '## [%s] - %s\n' "$VERSION" "$DATE"
[ -z "$SEC_Added" ] || printf '\n### Added\n\n%s' "$SEC_Added"
[ -z "$SEC_Changed" ] || printf '\n### Changed\n\n%s' "$SEC_Changed"
[ -z "$SEC_Fixed" ] || printf '\n### Fixed\n\n%s' "$SEC_Fixed"
[ -z "$SEC_Sort" ] || printf '\n### To sort\n\n%s' "$SEC_Sort"
printf 'release-notes: %s PR(s) between %s and %s; sort the entries, add Removed by hand, then edit.\n' "$NPR" "$FROM" "$TO" >&2
[ "$UNREAD" -eq 0 ] || exit 1
exit 0
