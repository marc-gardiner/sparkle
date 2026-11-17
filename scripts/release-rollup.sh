#!/usr/bin/env bash
# The release rollup: one markdown table per version, from the per-task quality evidence
# (ROADMAP.md Phase 87, Wave 4; docs/quality-programme-design.md § The release rollup). Kept apart from Phase
# 29's structural report: this reads evidence lines only, never the code.
#
# A "version boundary" is a version file: .sparkle/roadmap/versions/<version>.md on the metadata
# branch lists feature slugs; each feature file .sparkle/roadmap/<feat>.md holds a `tasks:` graph;
# a task is CLOSED when .sparkle/completed/<slug>-closeout.md is on the branch (the same test
# scripts/scout-ready.sh uses). Only closed tasks are counted; open ones are named, not counted.
# Everything is read with `git show` / `git ls-tree` from <ref>, never the working tree.
#
# For each closed task and each dimension, the task's lines are folded as quality-profile.sh
# folds them (docs/quality-programme-design.md § The sparkle profile, first part): the last pass or fail line wins (a later phase beats an earlier one);
# otherwise a line that is not skipped means "not covered"; otherwise all lines skipped means
# "skipped"; no line at all means "no evidence". A task with no evidence line anywhere (no task
# file, or no lines in it) is "no evidence" in every row and is also named on its own line: it is
# counted, never met.
#
# Usage (from the project root):
#   release-rollup.sh --ref <metadata_branch> <version-slug>
#
# Output (markdown, to stdout; it stores nothing and reads no clock):
#   # Release rollup: <version>
#   a line each for status, features, closed tasks (n of m) and open tasks (names);
#   a table, one row per dimension that has at least one evidence line among the closed tasks,
#   sorted by dimension id (byte order):
#     | Dimension | Met | Missed | Skipped | Not covered | No evidence | Missed by |
#   where "Missed by" is the missing tasks' slugs, sorted, comma-joined (- when none);
#   `No evidence lines: <slugs>` when a closed task has none anywhere;
#   `n/a for this project: <id> (<reason>)` for each dimension .sparkle/quality.md on <ref> marks
#   n/a (they are not in the table: there is nothing to count).
#   No total, no percentage, no score: a row is a count of tasks, and a miss is not offset by
#   passes elsewhere.
# Every task's evidence lines are first checked by quality-evidence.sh --render (its evidence-line checks).
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 0 = printed. 1 = FAIL: a task's evidence lines fail their check, a listed feature file is
# missing, or quality.md fails its topology check. 2 = usage/error (no such ref or version).

set -uo pipefail
export LC_ALL=C

die() { printf 'release-rollup: %s\n' "$1" >&2; exit 2; }
fail() { printf 'FAIL  %s\nrelease-rollup: FAIL\n' "$1"; exit 1; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LINES_AWK="$SCRIPT_DIR/lib/evidence-lines.awk"
TOPO="$SCRIPT_DIR/quality-topology-check.sh"
EVID="$SCRIPT_DIR/quality-evidence.sh"
# shellcheck source=lib/metadata-branch.sh
. "$SCRIPT_DIR/lib/metadata-branch.sh"

USAGE="usage: release-rollup.sh --ref <metadata_branch> <version-slug>"
REF="" VERSION=""
while [ $# -gt 0 ]; do
  case "$1" in
    --ref) [ $# -ge 2 ] || die "--ref takes a branch"; REF="$2"; shift 2 ;;
    -*) die "unknown flag '$1' — the only flag is --ref; there is no override. $USAGE" ;;
    *) [ -z "$VERSION" ] || die "one version at a time. $USAGE"; VERSION="$1"; shift ;;
  esac
done
[ -n "$REF" ] && [ -n "$VERSION" ] || die "$USAGE"
case "$VERSION" in *[!A-Za-z0-9._-]*|"") die "'$VERSION' is not a version slug (letters, digits, . _ -)" ;; esac

CID=$(mb_commit . "$REF") || die "ref '$REF' not found in this repository — run from the project root, and name the metadata branch"

TMP=$(mktemp -d "${TMPDIR:-/tmp}/release-rollup.XXXXXX") || die "cannot make a temporary folder"
trap 'rm -rf "$TMP"' EXIT

show() { git show "$CID:$1" 2>/dev/null | tr -d '\r'; }

vfile=$(show ".sparkle/roadmap/versions/$VERSION.md") && [ -n "$vfile" ] \
  || die "no version file .sparkle/roadmap/versions/$VERSION.md on $REF"

# frontmatter of a file on stdin: the lines between the first two ---
front() { awk 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit } NR > 1 { print }'; }

status=$(printf '%s\n' "$vfile" | front | sed -n 's/^status:[[:space:]]*//p' | head -1 | sed 's/[[:space:]]*#.*//; s/[[:space:]]*$//')
FEATURES=()
while IFS= read -r l; do
  [ -n "$l" ] && FEATURES+=("$l")
done < <(printf '%s\n' "$vfile" | front \
  | awk '/^features:/ { on = 1; next } on && /^[[:space:]]*-[[:space:]]/ { sub(/^[[:space:]]*-[[:space:]]+/, ""); sub(/[[:space:]]*(#.*)?$/, ""); print; next } on && /^[^[:space:]]/ { on = 0 }')

# the tasks of every listed feature, in feature then graph order
TASKS=()
for feat in ${FEATURES[@]+"${FEATURES[@]}"}; do
  gf=$(show ".sparkle/roadmap/$feat.md") && [ -n "$gf" ] \
    || fail ".sparkle/roadmap/$feat.md is listed by $VERSION but is not on $REF"
  while IFS= read -r s; do
    [ -n "$s" ] && TASKS+=("$s")
  done < <(printf '%s\n' "$gf" | front | sed -n 's/^[[:space:]]*-[[:space:]]*slug:[[:space:]]*//p' | sed 's/[[:space:]]*#.*//; s/[[:space:]]*$//')
done

# closed = a close-out on the branch
declare -A CLOSEOUT=()
while IFS= read -r p; do
  b=${p##*/}; case "$b" in *-closeout.md) CLOSEOUT[${b%-closeout.md}]=1 ;; esac
done < <(git ls-tree --name-only "$CID" .sparkle/completed/ 2>/dev/null | tr -d '\r')

CLOSED=() OPEN=()
for s in ${TASKS[@]+"${TASKS[@]}"}; do
  if [ -n "${CLOSEOUT[$s]+x}" ]; then CLOSED+=("$s"); else OPEN+=("$s"); fi
done

# per closed task: fold its lines
declare -A RES=() KEY=() MISS=() SEEN=() DIMS=()
NOEV=()
for s in ${CLOSED[@]+"${CLOSED[@]}"}; do
  f="$TMP/$s.md"
  if ! git show "$CID:.sparkle/tasks/$s.md" > "$f" 2>/dev/null; then NOEV+=("$s"); continue; fi
  out=$(bash "$EVID" --render "$f" 2>&1 < /dev/null) || {
    printf '%s\n' "$out" | grep '^FAIL'
    printf 'release-rollup: FAIL — the evidence lines in .sparkle/tasks/%s.md on %s do not pass scripts/quality-evidence.sh --render\n' "$s" "$REF"
    exit 1
  }
  any=0
  while IFS=$'\t' read -r kind ph rest; do
    [ "$kind" = Q ] || continue
    IFS=$'\x1f' read -r id _ _ _ _ res <<< "${rest// | /$'\x1f'}"
    any=1; DIMS[$id]=1; SEEN[$s:$id]=1
    case "$res" in
      pass|fail)
        if [ "$ph" = - ]; then k=-1; else k="$ph"; fi
        if [ -z "${KEY[$s:$id]+x}" ] || [ "$k" -ge "${KEY[$s:$id]}" ]; then KEY[$s:$id]="$k"; RES[$s:$id]="$res"; fi ;;
      "skipped — "*) ;;
      *) MISS[$s:$id]=1 ;;
    esac
  done < <(awk -f "$LINES_AWK" "$f")
  [ "$any" = 1 ] || NOEV+=("$s")
done

join() { local IFS=,; printf '%s' "$*" | sed 's/,/, /g'; }

printf '# Release rollup: %s\n\n' "$VERSION"
printf -- '- status: %s\n' "${status:--}"
printf -- '- features: %s\n' "$( [ "${#FEATURES[@]}" -gt 0 ] && join "${FEATURES[@]}" || printf -)"
printf -- '- closed tasks: %s of %s\n' "${#CLOSED[@]}" "${#TASKS[@]}"
printf -- '- open tasks (not counted): %s\n\n' "$( [ "${#OPEN[@]}" -gt 0 ] && join "${OPEN[@]}" || printf -)"

if [ "${#CLOSED[@]}" -eq 0 ]; then
  printf 'No closed task in this version yet, so there is nothing to roll up.\n'
else
  printf '| Dimension | Met | Missed | Skipped | Not covered | No evidence | Missed by |\n'
  printf '|---|---|---|---|---|---|---|\n'
  while IFS= read -r id; do
    [ -n "$id" ] || continue
    met=0 mis=0 skp=0 nc=0 ne=0 who=()
    for s in ${CLOSED[@]+"${CLOSED[@]}"}; do
      if [ -n "${RES[$s:$id]+x}" ]; then
        if [ "${RES[$s:$id]}" = pass ]; then met=$((met + 1)); else mis=$((mis + 1)); who+=("$s"); fi
      elif [ -n "${MISS[$s:$id]+x}" ]; then nc=$((nc + 1))
      elif [ -n "${SEEN[$s:$id]+x}" ]; then skp=$((skp + 1))
      else ne=$((ne + 1)); fi
    done
    sorted=$(printf '%s\n' "${who[@]-}" | sort | grep . | paste -sd, - | sed 's/,/, /g')
    printf '| %s | %s | %s | %s | %s | %s | %s |\n' "$id" "$met" "$mis" "$skp" "$nc" "$ne" "${sorted:--}"
  done < <(printf '%s\n' "${!DIMS[@]}" | sort)
  if [ "${#NOEV[@]}" -gt 0 ]; then
    sortedn=$(printf '%s\n' "${NOEV[@]}" | sort | paste -sd, - | sed 's/,/, /g')
    printf '\nNo evidence lines: %s\n' "$sortedn"
  fi
fi

# dimensions the project marked n/a (nothing to count), from quality.md on the ref
if git show "$CID:.sparkle/quality.md" > "$TMP/quality.md" 2>/dev/null; then
  eff=$(bash "$TOPO" --effective "$TMP/quality.md" 2>&1 < /dev/null) \
    || fail "the quality topology on $REF does not pass scripts/quality-topology-check.sh"
  while IFS=$'\t' read -r id mode _; do
    case "$mode" in "n/a — "*) printf 'n/a for this project: %s (%s)\n' "$id" "${mode#n/a — }" ;; esac
  done <<< "$(printf '%s\n' "$eff" | tr -d '\r')"
fi
exit 0
