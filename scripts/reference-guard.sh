#!/usr/bin/env bash
# Deterministic check that every path the plugin's prose points at actually exists.
#
# Sparkle's commands and agents navigate by prose: a step says "read
# ${CLAUDE_PLUGIN_ROOT}/context/foo.md" and an agent reads it. A reference to a file
# that isn't there does not fail loudly — the agent improvises, or writes a duplicate
# of something it had no reason to know existed. That is a correctness bug in the
# instructions, and it is checkable, so it is a check (ROADMAP.md Phase 4).
#
# Three reference kinds, all resolved against the repo root this script ships in:
#
#   plugin-path  ${CLAUDE_PLUGIN_ROOT}/<path>  — the plugin-root form used across commands/,
#       agents/, context/ and templates/. A trailing glob segment (build-*.md)
#       passes when at least one file matches; a bare directory must exist as one.
#   repo-path  scripts/<name>.sh, hooks/<name>.sh, templates/<name>  — repo-relative paths
#       named in backticks. Same failure, written a different way.
#   section-cite  `§ Heading Text` (same file) or `path/to/file.md § Heading Text` (cross-file)
#       — a named-section citation, checked in SECTION_CITE_SCOPE below. Steps and sections are
#       named by their headings, not numbered (the `/sparkle:ignite` command family went first,
#       2026-09-11, then the rest of the plugin's prose), because a bare numeric label tells a
#       reader nothing and nothing ever checked whether it still existed where cited; a
#       renumbering once broke a live cross-reference, silently, which is what section-cite
#       catches automatically. A citation may quote a shortened prefix of a long heading —
#       checked as a substring — and never contains its own backtick even when the real
#       heading does (the check strips backticks off the heading before comparing, so the
#       citation stays a single plain span). A cross-file citation names the file by its path
#       from the repo root (a `${CLAUDE_PLUGIN_ROOT}/` prefix is allowed), or by its path from
#       the citing file's own folder.
#
#       One kind of citation is not checked: one of a *target project's* runtime Sparkle file
#       (`profile.md`, anything under `.sparkle/`) that has no path on disk in Sparkle's own
#       repo. Those are not stale references, they are instructions about a file that only
#       exists once a consumer project has run `/sparkle:ignite`, and section-cite would
#       wrongly fail every one of them. Every other citation in scope is checked in full.
#
# Scanned: every tracked *.md outside docs/. docs/ is design-record
# prose that deliberately cites files as they stood at the time; ROADMAP.md and
# CHANGELOG.md name paths that are gone or not yet built, which is their job.
# `.untracked/` is gitignored local scratch — never part of the repo, so a stale
# path in there is not a defect in the plugin's instructions. It was being scanned
# anyway until ROADMAP.md Phase 52 PR1, which is why this guard reported FAIL on a
# clean checkout. A directory below the root that holds its own `.git` (a file for a
# git worktree, a directory for a clone) is another repo and is skipped too: Claude
# Code keeps its worktrees at .claude/worktrees/<name> inside the main checkout,
# untracked, each a copy of the repo at another commit, and their stale paths made
# the guard FAIL there while it passed inside any worktree.
#
# Usage: reference-guard.sh [repo-root]
# No override flag, per scripts/commit-guard.sh. Exit 0 = PASS, 1 = FAIL, 2 = usage.

set -o pipefail

ROOT="${1:-}"
if [ -z "$ROOT" ]; then
  ROOT=$(cd "$(dirname "$0")/.." 2>/dev/null && pwd) || { echo "reference-guard: cannot resolve repo root" >&2; exit 2; }
fi
[ -d "$ROOT" ] || { echo "reference-guard: not a directory: $ROOT" >&2; exit 2; }

fail=0
report() { fail=1; printf '  - %s\n' "$1"; }

# --- Declared-missing components -------------------------------------------------
#
# A path the plugin's prose points at that does NOT exist yet, and is known not to.
# Every entry is `<path-prefix>|<why>`, and the entry is a claim that gets checked:
# if a declared-missing path turns up on disk, the guard FAILS on the stale entry
# rather than quietly passing. That is what keeps this from being a skip list.
#
# This is not the caller-supplied override the no-override convention forbids: it is
# in-repo, reviewed with the diff, and names a roadmap item. A NEW dangling reference
# is still a hard failure — which is the whole point, because the one entry this list
# held went unnoticed for months precisely because nothing checked.
#
# benchmark/ was declared-missing here (ROADMAP.md Phase 14) until it was built, and
# benchmark/baselines/hello-world- until the first baseline landed (2026-10-28) — each
# removed rather than left stale once the path existed for real. context/model-map.md
# (ROADMAP.md Phase 89) went the same way.
DECLARED_MISSING="
"

declared_missing() {
  local path="$1" line prefix
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    prefix=${line%%|*}
    case "$path" in "$prefix"*) return 0 ;; esac
  done <<EOF
$DECLARED_MISSING
EOF
  return 1
}

# --- section-cite scope ----------------------------------------------------------------------
#
# Files section-cite actually checks (as the CITING file — the section being cited can be in
# any file on disk). Every plugin file now names a step or a section by its heading, so the
# scope is the plugin's own prose: a folder ending in "/" matches every file under it, anything
# else is one file. Benchmark fixtures, vendor/ and tools/ are not plugin prose and stay out. A
# new folder of plugin prose is added here on purpose.
SECTION_CITE_SCOPE="commands/ agents/ context/ templates/ .claude/ .github/ README.md CLAUDE.md"

in_section_cite_scope() {
  local rel="$1" entry entries
  read -ra entries <<< "$SECTION_CITE_SCOPE"
  for entry in "${entries[@]}"; do
    case "$entry" in
      */) case "$rel" in "$entry"*) return 0 ;; esac ;;
      *) [ "$rel" = "$entry" ] && return 0 ;;
    esac
  done
  return 1
}

# A citation of a file only a project that ran /sparkle:ignite holds (its .sparkle/ files and its
# profile.md) names a file that has no path in this repo; it is an instruction about the
# project's file, not a stale reference, so it is not checked. Only those citations are
# excluded: a citation of any other file is checked in full.
target_project_file() {
  case "$1" in
    profile.md|.sparkle/*|*[\ /]profile.md) return 0 ;;
  esac
  return 1
}

# A reference resolves if the path exists, or (for a glob) if anything matches it.
resolves() {
  local target="$ROOT/$1"
  [ -e "$target" ] && return 0
  case "$1" in
    *'*'*)
      # Glob the RELATIVE pattern from inside $ROOT, never the joined path. The
      # old form word-split "$ROOT/$1" to expand the glob, which also split on
      # the spaces in the repo root, so on any install path containing one every
      # globbed reference was reported dangling — and there is no override, so
      # the gate was unusable on such an install (BUG-20, ROADMAP.md Phase 54).
      #
      # A subshell so `cd` and `nullglob` cannot leak: this runs once per
      # reference. An array rather than a `for` over a command substitution,
      # because the latter re-splits the RESULT on IFS and would break on a
      # matched filename containing a space — the same bug one layer down.
      # nullglob makes an unmatched pattern expand to nothing, so the count is 0
      # rather than the literal pattern.
      (
        cd "$ROOT" 2>/dev/null || exit 1
        shopt -s nullglob
        # shellcheck disable=SC2206
        local_matches=($1)
        [ ${#local_matches[@]} -gt 0 ]
      ) && return 0 ;;
  esac
  return 1
}

scanned=0
checked=0
missing_hits=0

# The files in scope, in find order. benchmark/.runs/ is gitignored scratch: each run
# copies the whole tree as it was, so a path deleted since then dangles there forever
# and failed every local run while CI, which never has the directory, passed.
#
# The same find also prints every `.git` it meets, file or directory, and does not
# walk into one. A `.git` below the root marks a nested repo (see the header), and
# every file under that repo's directory is left out. The markers are collected
# first because find can list a directory's markdown before its `.git`. In a plain
# clone the root's own .git is the only one, so the list of files is unchanged.
FOUND=(); NESTED=(); SCAN=()
while IFS= read -r f; do FOUND+=("$f"); done < <(find "$ROOT" -name node_modules -prune -o -name .git -prune -print -o -name '*.md' -type f -print)
for f in "${FOUND[@]}"; do
  rel="${f#"$ROOT"/}"
  case "$rel" in */.git) NESTED+=("${rel%.git}") ;; esac
done
for f in "${FOUND[@]}"; do
  rel="${f#"$ROOT"/}"
  case "$rel" in
    .git|*/.git) continue ;;
    docs/*|ROADMAP.md|CHANGELOG.md|tests/*|.untracked/*|benchmark/.runs/*) continue ;;
  esac
  for n in "${NESTED[@]}"; do case "$rel" in "$n"*) continue 2 ;; esac; done
  SCAN+=("$f")
done

# Every plugin-path and repo-path reference in every file, extracted in ONE awk pass (batched by
# xargs) and sorted once. The loop below used to run `grep | sort` twice per file,
# plus a `tr` — six processes for each of ~250 markdown files on a guard CI runs
# on every push. Records are "<file-index> TAB <1|2> TAB <ref>", sorted by index,
# then rule, then ref (the old per-file `sort -u`, same collation), so reports come
# out in exactly the order they always did. The awk matches with the same patterns
# the greps used; a match loop over each line reproduces `grep -o`'s leftmost,
# non-overlapping matches.
REFS=$(mktemp "${TMPDIR:-/tmp}/reference-guard.XXXXXX") || { echo "reference-guard: cannot create a temp file" >&2; exit 2; }
trap 'rm -f "$REFS" "$REFS.idx"' EXIT
for i in "${!SCAN[@]}"; do printf '%s\t%s\n' "$i" "${SCAN[i]}"; done > "$REFS.idx"
if [ "${#SCAN[@]}" -gt 0 ]; then
  printf '%s\0' "${SCAN[@]}" | xargs -0 awk -v idxfile="$REFS.idx" '
    BEGIN {
      FS = "\n"
      while ((getline l < idxfile) > 0) { t = index(l, "\t"); pos[substr(l, t + 1)] = substr(l, 1, t - 1) }
      close(idxfile)
    }
    FILENAME != cur { cur = FILENAME; idx = pos[FILENAME] }
    {
      line = $0
      while (match(line, /\$\{CLAUDE_PLUGIN_ROOT\}\/[A-Za-z0-9._*\/-]*/)) {
        print idx "\t1\t" substr(line, RSTART, RLENGTH)
        line = substr(line, RSTART + RLENGTH)
      }
      line = $0
      while (match(line, /`(scripts|hooks|templates|agents|commands|benchmark|graph|context)\/[A-Za-z0-9._*\/-]*`/)) {
        print idx "\t2\t" substr(line, RSTART + 1, RLENGTH - 2)
        line = substr(line, RSTART + RLENGTH)
      }
    }' | sort -t "$(printf '\t')" -k1,1n -k2,2n -k3 -u > "$REFS"
else
  : > "$REFS"
fi

# The sorted records, as three parallel indexed arrays (not `declare -A`: this guard
# runs under macOS's bash 3.2). They are in file-index order, so the loop below walks
# them with one cursor, taking each file's plugin-path run and then its repo-path run.
RI=(); RK=(); RR=()
while IFS=$'\t' read -r ri rk rref; do
  RI+=("$ri"); RK+=("$rk"); RR+=("$rref")
done < "$REFS"
cursor=0


for fi in "${!SCAN[@]}"; do
  f="${SCAN[fi]}"
  rel="${f#"$ROOT"/}"
  scanned=$((scanned + 1))
  # Taken in this shell, not a $(...) subshell, so the cursor advance sticks.
  r1=""; while [ "$cursor" -lt "${#RI[@]}" ] && [ "${RI[cursor]}" -eq "$fi" ] && [ "${RK[cursor]}" -eq 1 ]; do
    r1+="${RR[cursor]}"$'\n'; cursor=$((cursor + 1)); done
  r2=""; while [ "$cursor" -lt "${#RI[@]}" ] && [ "${RI[cursor]}" -eq "$fi" ] && [ "${RK[cursor]}" -eq 2 ]; do
    r2+="${RR[cursor]}"$'\n'; cursor=$((cursor + 1)); done

  # plugin-path — ${CLAUDE_PLUGIN_ROOT}/<path>. Strip trailing punctuation prose leaves behind.
  # A bracket expression as a %% pattern still only ever matches ONE character
  # (the alternation is over single characters, not a repeatable class), so a
  # single strip left two of an ellipsis's three dots captured as part of a
  # real path immediately followed by "..." in prose — the file existed, the
  # two-dot-suffixed path did not (bug hunt 2026-09-26, BUG-44). Loop the
  # strip until nothing more comes off.
  while IFS= read -r ref; do
    [ -z "$ref" ] && continue
    path=${ref#'${CLAUDE_PLUGIN_ROOT}/'}
    while :; do
      stripped=${path%%[.,:;\`\)]}
      [ "$stripped" = "$path" ] && break
      path=$stripped
    done
    checked=$((checked + 1))
    resolves "$path" && continue
    # repo-path already exempts a declared-missing target cited in backtick form;
    # plugin-path reported on the identical target immediately whenever it didn't
    # resolve, with no equivalent exemption — same path, same declared-missing
    # status, opposite verdict purely from which documented reference syntax
    # was used (bug hunt 2026-09-26, BUG-43).
    declared_missing "$path" && { missing_hits=$((missing_hits + 1)); continue; }
    report "plugin-path $rel: \${CLAUDE_PLUGIN_ROOT}/$path does not exist"
  done <<< "$r1"

  # repo-path — repo-relative paths in backticks, limited to the directories that hold
  # executables, templates, and context files. Prose names these constantly and
  # they move — `context/` was added (ROADMAP.md Phase 11) when phase-gates.md
  # split and most backticked `context/…` refs turned out to be unguarded.
  while IFS= read -r ref; do
    [ -z "$ref" ] && continue
    checked=$((checked + 1))
    resolves "$ref" && continue
    declared_missing "$ref" && { missing_hits=$((missing_hits + 1)); continue; }
    report "repo-path $rel: \`$ref\` does not exist"
  done <<< "$r2"

  # section-cite — named-section citations, `§ Heading Text` or `path § Heading Text`, both
  # inside one backtick span (a span split across two lines is an authoring bug —
  # the grep below is single-line, same as plugin-path/repo-path, so it would silently miss half
  # a broken citation rather than flag it; keep every citation on one line).
  # Scoped to SECTION_CITE_SCOPE (see above).
  #
  # Spans are read by splitting each line on its backticks: the 2nd, 4th, 6th…
  # pieces are inside a span, and the last piece only counts if a backtick closes
  # it. The old `grep -o '`[^`]*§[^`]*`'` could start a match at the CLOSING
  # backtick of one span, so a `§` in plain prose between two spans on one line
  # was read as a citation and failed — and that match used up the next span's
  # opening backtick, so a real citation after it was never checked.
  in_section_cite_scope "$rel" && while IFS= read -r ref; do
    [ -z "$ref" ] && continue
    checked=$((checked + 1))
    case "$ref" in
      '§ '*) target_file="$rel"; needle="${ref#'§ '}" ;;
      *' § '*) target_file="${ref%% § *}"; needle="${ref#* § }" ;;
      *) continue ;;
    esac
    target_project_file "$target_file" && continue
    # A path may carry the plugin-root prefix, and a file next to the citing one may be named by
    # its short path (`capture.md § ...` in context/verify/, `build-steps/tdd.md § ...` in context/).
    target_file=${target_file#'${CLAUDE_PLUGIN_ROOT}/'}
    if [ -f "$ROOT/$target_file" ]; then
      target_path="$ROOT/$target_file"
    elif [ -f "$ROOT/$(dirname "$rel")/$target_file" ]; then
      target_path="$ROOT/$(dirname "$rel")/$target_file"
    else
      report "section-cite $rel: \`$ref\` — target file $target_file does not exist"
      continue
    fi
    # Headings may carry their own inline backticks (e.g. a heading naming a
    # file); the citation never does, by convention, so strip backticks off
    # the heading side only before the substring check.
    if ! grep -h '^#\{1,6\} ' "$target_path" 2>/dev/null | tr -d '`' | grep -qF -- "$needle"; then
      report "section-cite $rel: \`$ref\` — no heading in $target_file contains \"$needle\""
    fi
  done < <(awk -F'`' '{ for (i = 2; i < NF; i += 2) if (index($i, "§")) print $i }' "$f" | sort -u)
done

# A declared-missing entry is a claim about the repo, so it is checked like any other.
# Once the component lands, the entry is stale and must go — otherwise the list slowly
# becomes the skip list it is written not to be.
while IFS= read -r line; do
  [ -z "$line" ] && continue
  prefix=${line%%|*}
  # A declared-missing entry is a PREFIX (declared_missing() above matches
  # "$prefix"*), so its staleness is "anything now starts with it" — not "the
  # prefix itself exists". `benchmark/baselines/hello-world-` is never a file;
  # `hello-world-2026-09-01.json` is. Testing `-e` on the bare prefix meant the declared-missing check
  # could never fire for the one entry this list holds, so the first baseline
  # to land would have stayed silently exempt forever (bug hunt 2026-09-27,
  # BUG-76). Globbed from inside $ROOT with the prefix quoted, so neither a
  # space in the root nor a metacharacter in the prefix changes the match.
  if [ -e "$ROOT/$prefix" ] || ( cd "$ROOT" 2>/dev/null || exit 1; shopt -s nullglob; m=( "$prefix"* ); [ ${#m[@]} -gt 0 ] ); then
    report "declared-missing: entry is stale: $prefix now exists — remove it from DECLARED_MISSING in $(basename "$0")"
  fi
done <<EOF
$DECLARED_MISSING
EOF

[ "$scanned" -eq 0 ] && { echo "reference-guard: no markdown files found under $ROOT" >&2; exit 2; }

if [ "$fail" -eq 1 ]; then
  echo "VERDICT: FAIL"
  exit 1
fi
if [ "$missing_hits" -gt 0 ]; then
  echo "reference-guard: $missing_hits reference(s) point at declared-missing components (see DECLARED_MISSING):"
  printf '%s\n' "$DECLARED_MISSING" | sed '/^$/d; s/^/  ! /'
fi
echo "reference-guard: $checked references across $scanned files, all resolve"
echo "VERDICT: PASS"
exit 0
