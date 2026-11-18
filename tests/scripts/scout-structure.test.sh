#!/usr/bin/env bash
# Tests for scripts/scout-structure.sh: Scout's structure report (mode A, for the Scout agent's
# prompt) and the per-task lines (mode B, for the approval's STRUCTURE block).
#
# The properties worth pinning: with no ledger, or no rows in it, both modes print nothing, so
# Scout's prompt and approval are what they were; the limits and the streak are read from
# structure-scan.sh and futures-ledger.sh, never copied (a copy of the scripts with other limits
# gives other readings); the ledger and the items are read from --ref, not the working tree; only
# proposed structure items are shown, and only when they name the file as a whole path; and no
# prose from an item reaches the output. No test here can see whether a split gets better.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT="$(cd "$(dirname "$ASSERT")/../.." && pwd)"
GUARD="$REPO_ROOT/scripts/scout-structure.sh"

expect_empty() {
  if [ -z "$OUTPUT" ]; then _ok; else _no "expected no output, got: $OUTPUT"; fi
}

# src_file <repo> <path> <lines> <imports> -- a source file of exactly <lines> lines, the first
# <imports> of them import lines.
src_file() {
  local r="$1" p="$2" n="$3" m="$4" i
  mkdir -p "$r/$(dirname -- "$p")"
  { i=1
    while [ "$i" -le "$m" ]; do printf "import x%s from 'x%s'\n" "$i" "$i"; i=$((i + 1)); done
    while [ "$i" -le "$n" ]; do printf 'const a%s = 1\n' "$i"; i=$((i + 1)); done
  } > "$r/$p"
}

# ledger <repo> <hotspots>... -- the ledger with its header and one row per argument, oldest
# first; each argument is that row's Hotspots cell (space-separated, already encoded).
ledger() {
  local r="$1" h d=1; shift
  mkdir -p "$r/.sparkle"
  { printf '# Futures Ledger\n\n'
    printf '| Date | Task | Large | MaxLines | MaxImports | Test%% | TODOs | Hotspots |\n'
    printf '|------|------|------:|---------:|-----------:|------:|------:|----------|\n'
    for h in "$@"; do printf '| 2026-11-0%s | t%s | 1 | 600 | 16 | 0 | 0 | %s |\n' "$d" "$d" "$h"; d=$((d + 1)); done
  } > "$r/.sparkle/futures-ledger.md"
}

# item <repo> <name> <frontmatter lines> <body> -- a roadmap item, written as given.
item() {
  mkdir -p "$1/.sparkle/roadmap"
  printf -- '---\nversion: next\n%s\n---\n\n# Item\n\n%s\n' "$3" "$4" > "$1/.sparkle/roadmap/$2"
}

save() { git -C "$1" add -A && git -C "$1" commit -qm "${2:-save}"; }

# strained <repo> -- src/big.ts at 600 lines and 16 imports, src/small.ts small, both committed.
strained() {
  src_file "$1" src/big.ts 600 16
  src_file "$1" src/small.ts 20 1
}

# streak_repo -- a repo where src/big.ts is in a three-close-out streak and a crossing names it.
streak_repo() {
  local r; r=$(mk_repo)
  strained "$r"
  ledger "$r" "src/big.ts" "src/big.ts src/small.ts" "src/big.ts"
  item "$r" refactor-src-big-ts.md "status: proposed" \
    "## Why it matters
THRESHOLD recurring-hotspot | refactor-src-big-ts | src/big.ts was touched in 3 consecutive close-outs. IGNORE-THIS-PROSE"
  save "$r"
  printf '%s' "$r"
}

# --- no ledger: nothing changes ---------------------------------------------------------------

t "no ledger: both modes print nothing and exit 0, even for a file over both limits that a proposed item names"
r=$(mk_repo); strained "$r"
item "$r" split-big.md "status: proposed" "recurring-hotspot: src/big.ts"
save "$r"
run_guard --root "$r"
expect_exit 0
expect_empty
run_guard --root "$r" src/big.ts src/small.ts
expect_exit 0
expect_empty

t "a ledger with its header and no rows prints nothing in either mode"
r=$(mk_repo); strained "$r"; ledger "$r"; save "$r"
run_guard --root "$r"
expect_exit 0
expect_empty
run_guard --root "$r" src/big.ts
expect_exit 0
expect_empty

t "one row (the baseline): no streak, so the report is empty; mode B still names a file over a limit"
r=$(mk_repo); strained "$r"; ledger "$r" "src/big.ts"; save "$r"
run_guard --root "$r"
expect_exit 0
expect_empty
run_guard --root "$r" src/big.ts
expect_exit 0
expect_out "structure: src/big.ts | 600 lines (limit 500); 16 imports (limit 15)"
expect_no_out "close-outs running"

# --- mode A: the report --------------------------------------------------------------------------

t "a streak: the report's first two lines are the instructions, then the ledger line, the file and its item"
r=$(streak_repo)
run_guard --root "$r"
expect_exit 0
first=$(printf '%s\n' "$OUTPUT" | sed -n 1p)
second=$(printf '%s\n' "$OUTPUT" | sed -n 2p)
third=$(printf '%s\n' "$OUTPUT" | sed -n 3p)
if [ "$first" = "STRUCTURE REPORT: files that close-outs have already marked as strained, from the futures ledger and the proposed roadmap items. Written by scripts/scout-structure.sh; a reading, not a gate." ]; then _ok; else _no "first line: $first"; fi
if [ "$second" = "When a task in your split will change one of these files, either cut a make-room task ahead of it, listed in blocked_by of the task that changes it, or say in one line why not. Your split still comes from tracing this request." ]; then _ok; else _no "second line: $second"; fi
if [ "$third" = "Ledger: 3 reading(s), newest 2026-11-03." ]; then _ok; else _no "third line: $third"; fi
expect_out "structure: src/big.ts | 600 lines (limit 500); 16 imports (limit 15); 3 close-outs running
item: src/big.ts | crossing | .sparkle/roadmap/refactor-src-big-ts.md"

t "no prose from a roadmap item reaches the report"
r=$(streak_repo)
run_guard --root "$r"
expect_no_out "IGNORE-THIS-PROSE"
expect_no_out "consecutive"

t "the report names only streak files: a file over a limit in no streak is left to mode B"
r=$(mk_repo); strained "$r"; src_file "$r" src/other.ts 700 0
ledger "$r" "src/big.ts" "src/big.ts" "src/big.ts src/other.ts"; save "$r"
run_guard --root "$r"
expect_out "structure: src/big.ts |"
expect_no_out "src/other.ts"
run_guard --root "$r" src/other.ts
expect_out "structure: src/other.ts | 700 lines (limit 500)"

t "a broken streak prints no report"
r=$(mk_repo); strained "$r"; ledger "$r" "src/big.ts" "src/small.ts" "src/big.ts"; save "$r"
run_guard --root "$r"
expect_exit 0
expect_empty

t "a file in a streak and under both limits reads only its streak"
r=$(mk_repo); strained "$r"; ledger "$r" "src/small.ts" "src/small.ts" "src/small.ts"; save "$r"
run_guard --root "$r"
expect_out "structure: src/small.ts | 3 close-outs running"

t "a path with a space in it comes back decoded from the ledger and is measured"
r=$(mk_repo); src_file "$r" "src/my file.ts" 501 0
ledger "$r" "src/my%20file.ts" "src/my%20file.ts" "src/my%20file.ts"; save "$r"
run_guard --root "$r"
expect_out "structure: src/my file.ts | 501 lines (limit 500); 3 close-outs running"

# --- mode B: one task's files ------------------------------------------------------------------

t "mode B: one line per strained file, in the order given, and nothing for a file with no part and no item"
r=$(streak_repo)
run_guard --root "$r" src/small.ts src/big.ts src/none.ts
expect_exit 0
expect_out "structure: src/big.ts | 600 lines (limit 500); 16 imports (limit 15); 3 close-outs running
item: src/big.ts | crossing | .sparkle/roadmap/refactor-src-big-ts.md"
expect_no_out "src/small.ts"
expect_no_out "src/none.ts"
expect_no_out "STRUCTURE REPORT"
expect_no_out "Ledger:"

t "mode B: a file at a limit is not over it; one above it is"
r=$(mk_repo); src_file "$r" src/at.ts 500 15; src_file "$r" src/over.ts 501 16
ledger "$r" "src/x.ts"; save "$r"
run_guard --root "$r" src/at.ts src/over.ts
expect_no_out "src/at.ts"
expect_out "structure: src/over.ts | 501 lines (limit 500); 16 imports (limit 15)"

t "mode B: a file given twice prints once"
r=$(streak_repo)
run_guard --root "$r" src/big.ts src/big.ts
n=$(printf '%s\n' "$OUTPUT" | grep -c '^structure: src/big.ts ')
if [ "$n" = 1 ]; then _ok; else _no "expected one structure line, got $n" "$OUTPUT"; fi

t "mode B: an observation item that names a small file prints its item line alone"
r=$(mk_repo); strained "$r"; ledger "$r" "src/big.ts"
item "$r" small-seam.md "status: proposed" "src/small.ts hides a seam.

**Observed in**: t1"
save "$r"
run_guard --root "$r" src/small.ts
expect_out "item: src/small.ts | observation | .sparkle/roadmap/small-seam.md"
expect_no_out "structure: src/small.ts"

t "a path with a pipe in it is left out: it cannot be told apart from the line's fields"
# No file is made: Windows refuses a | in a file name. The item alone would print it.
r=$(mk_repo); ledger "$r" "src/x.ts"
item "$r" piped.md "status: proposed" "import-count src/a|b.ts"
save "$r"
run_guard --root "$r" "src/a|b.ts"
expect_exit 0
expect_empty

# --- which items count ---------------------------------------------------------------------------

t "items: only proposed structure items with no tasks are shown, and not profile-gaps, quality-gaps or doc-drift"
r=$(mk_repo); strained "$r"; ledger "$r" "src/x.ts"
item "$r" planned.md "status: planned" "recurring-hotspot src/small.ts"
item "$r" scheduled.md "status: proposed
tasks:
  - slug: a" "recurring-hotspot src/small.ts"
item "$r" no-origin.md "status: proposed" "src/small.ts is fine"
item "$r" doc-drift.md "status: proposed" "- src/small.ts says one thing

**Observed in**: t1"
item "$r" profile-gaps.md "status: proposed" "import-count src/small.ts"
item "$r" quality-gaps.md "status: proposed" "import-count src/small.ts"
item "$r" shown.md "status: proposed" "import-count src/small.ts"
save "$r"
run_guard --root "$r" src/small.ts
expect_out "item: src/small.ts | crossing | .sparkle/roadmap/shown.md"
expect_no_out "planned.md"
expect_no_out "scheduled.md"
expect_no_out "no-origin.md"
expect_no_out "doc-drift.md"
expect_no_out "profile-gaps.md"
expect_no_out "quality-gaps.md"

t "items: a crossing that an observation was merged into reads as a crossing"
r=$(mk_repo); strained "$r"; ledger "$r" "src/x.ts"
item "$r" merged.md "status: proposed" "file-at-leverage-size src/small.ts

**Observed in**: t1"
save "$r"
run_guard --root "$r" src/small.ts
expect_out "item: src/small.ts | crossing | .sparkle/roadmap/merged.md"

t "items: each of the four threshold ids marks a crossing"
for id in large-file-count file-at-leverage-size import-count recurring-hotspot; do
  r=$(mk_repo); strained "$r"; ledger "$r" "src/x.ts"
  item "$r" "c-$id.md" "status: proposed" "$id: src/small.ts"
  save "$r"
  run_guard --root "$r" src/small.ts
  expect_out "item: src/small.ts | crossing | .sparkle/roadmap/c-$id.md"
done

t "items: a longer path does not name the file; a path ending a sentence does"
r=$(mk_repo); strained "$r"; ledger "$r" "src/x.ts"
item "$r" longer.md "status: proposed" "import-count lib/src/small.ts and src/small.tsx and src/small.ts.bak"
item "$r" sentence.md "status: proposed" "import-count in \`src/small.ts\`. Also src/small.ts."
save "$r"
run_guard --root "$r" src/small.ts
expect_no_out "longer.md"
expect_out "item: src/small.ts | crossing | .sparkle/roadmap/sentence.md"

t "items: a CRLF item is read as LF"
r=$(mk_repo); strained "$r"; ledger "$r" "src/x.ts"
mkdir -p "$r/.sparkle/roadmap"
printf -- '---\r\nversion: next\r\nstatus: proposed\r\n---\r\n\r\nimport-count src/small.ts\r\n' > "$r/.sparkle/roadmap/crlf.md"
save "$r"
run_guard --root "$r" src/small.ts
expect_out "item: src/small.ts | crossing | .sparkle/roadmap/crlf.md"

# --- where it reads from ------------------------------------------------------------------------

t "--ref: the ledger and items come from the ref, never the working tree"
r=$(mk_repo); strained "$r"; save "$r"
git -C "$r" checkout -q -b meta
ledger "$r" "src/big.ts" "src/big.ts" "src/big.ts"
item "$r" split-big.md "status: proposed" "recurring-hotspot src/big.ts"
save "$r" "metadata"
git -C "$r" checkout -q -
run_guard --root "$r"
expect_exit 0
expect_empty
run_guard --root "$r" --ref meta
expect_out "structure: src/big.ts | 600 lines (limit 500); 16 imports (limit 15); 3 close-outs running"
expect_out "item: src/big.ts | crossing | .sparkle/roadmap/split-big.md"
ledger "$r" "src/big.ts" "src/big.ts" "src/big.ts"
run_guard --root "$r"
expect_empty

t "the lines and imports are the working tree's"
r=$(streak_repo)
src_file "$r" src/big.ts 650 2
run_guard --root "$r" src/big.ts
expect_out "structure: src/big.ts | 650 lines (limit 500); 3 close-outs running"

t "the limits and the streak are read from structure-scan.sh and futures-ledger.sh, not copied"
r=$(streak_repo)
d=$(mktemp -d "$TEST_TMP/scripts.XXXXXX"); mkdir -p "$d/lib"
cp "$REPO_ROOT/scripts/scout-structure.sh" "$REPO_ROOT/scripts/show-at.sh" "$d/"
cp "$REPO_ROOT/scripts/lib/source-files.sh" "$d/lib/"
sed 's/^REPO=""; TOUCHED=""; LIMIT=500;/REPO=""; TOUCHED=""; LIMIT=10;/; s/^IMPORT_LIMIT=15$/IMPORT_LIMIT=1/' \
  "$REPO_ROOT/scripts/structure-scan.sh" > "$d/structure-scan.sh"
sed 's/^HOTSPOT_STREAK=3 /HOTSPOT_STREAK=2 /' "$REPO_ROOT/scripts/futures-ledger.sh" > "$d/futures-ledger.sh"
if grep -q 'LIMIT=10;' "$d/structure-scan.sh" && grep -q '^IMPORT_LIMIT=1$' "$d/structure-scan.sh" \
   && grep -q '^HOTSPOT_STREAK=2 ' "$d/futures-ledger.sh"; then _ok; else _no "the fixture did not change the limits"; fi
run_cmd bash "$d/scout-structure.sh" --root "$r" src/small.ts
expect_out "structure: src/small.ts | 20 lines (limit 10)"
run_cmd bash "$d/scout-structure.sh" --root "$r" src/big.ts
expect_out "structure: src/big.ts | 600 lines (limit 10); 16 imports (limit 1); 2 close-outs running"

# --- usage ---------------------------------------------------------------------------------------

t "usage: an unknown flag, a missing value or a ref that does not resolve is exit 2"
r=$(mk_repo)
run_guard --root "$r" --bogus
expect_exit 2
expect_out "unknown argument '--bogus'"
run_guard --root "$r" --ref
expect_exit 2
run_guard --root "$r" --ref no-such-branch
expect_exit 2
expect_out "not a commit"
run_guard --root "$TEST_TMP"
expect_exit 2

t "a file after -- may start with a dash"
r=$(mk_repo); src_file "$r" "-odd.ts" 600 0; ledger "$r" "src/x.ts"; save "$r"
run_guard --root "$r" -- -odd.ts
expect_exit 0
expect_out "structure: -odd.ts | 600 lines (limit 500)"
