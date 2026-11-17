#!/usr/bin/env bash
# Tests for scripts/glossary-hash.sh (ROADMAP.md Phase 16 item 4) — the
# canonical terms_input_hash computation both the c4-glossary-aggregator
# agent (when it writes the hash) and /sparkle:doctor's glossary-staleness check (when it checks
# staleness) must share, so they cannot silently drift into two different
# algorithms.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

# mk_c4_repo — a throwaway git repo with a .sparkle/c4/{code,components}/
# tree, tracked and committed (the script reads via `git ls-files`, so an
# untracked file must NOT affect the hash).
mk_c4_repo() {
  local repo; repo=$(mk_repo)
  mkdir -p "$repo/.sparkle/c4/code" "$repo/.sparkle/c4/components"
  printf '%s' "$repo"
}

write_code_doc() {  # write_code_doc <repo> <name> <terms-body>
  local repo="$1" name="$2" body="$3"
  cat > "$repo/.sparkle/c4/code/$name" <<EOF
## Overview
irrelevant

## Terms
$body

## Source Files
irrelevant
EOF
}

write_component_doc() {  # write_component_doc <repo> <name> <glossary-body>
  local repo="$1" name="$2" body="$3"
  cat > "$repo/.sparkle/c4/components/$name" <<EOF
## Overview
irrelevant

## Glossary (Bounded Context)
$body

## Component Diagram
irrelevant
EOF
}

git_commit_all() {
  git -C "$1" add -A
  git -C "$1" commit -qm "c4 update"
}

run_hash() {
  OUTPUT=$(bash "$GLOSSARY_HASH" "$@" 2>&1)
  STATUS=$?
}

t "usage error with no repo root"
  run_hash
  expect_exit 2

t "usage error for a non-directory root"
  run_hash "$TEST_TMP/does-not-exist-at-all"
  expect_exit 2

t "no c4-code docs tracked at all: prints the empty-input hash, exits 0"
  repo=$(mk_c4_repo)
  run_hash "$repo"
  expect_exit 0
  expect_out "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"

t "one code doc, tracked: hash is deterministic across repeated runs"
  repo=$(mk_c4_repo)
  write_code_doc "$repo" "c4-code-billing.md" '| `Customer` | entity | 3 |'
  git_commit_all "$repo"
  run_hash "$repo"; first="$OUTPUT"
  run_hash "$repo"; second="$OUTPUT"
  [ -n "$first" ] && [ "$first" = "$second" ] && _ok || _no "expected a stable, non-empty hash across runs (got '$first' vs '$second')"

t "an untracked (uncommitted) code doc does not change the hash"
  repo=$(mk_c4_repo)
  write_code_doc "$repo" "c4-code-billing.md" '| `Customer` | entity | 3 |'
  git_commit_all "$repo"
  run_hash "$repo"; before="$OUTPUT"
  write_code_doc "$repo" "c4-code-scratch.md" '| `Whatever` | entity | 1 |'
  run_hash "$repo"; after="$OUTPUT"
  [ "$before" = "$after" ] && _ok || _no "untracked file changed the hash: '$before' vs '$after'"

t "committing that same doc DOES change the hash"
  repo=$(mk_c4_repo)
  write_code_doc "$repo" "c4-code-billing.md" '| `Customer` | entity | 3 |'
  git_commit_all "$repo"
  run_hash "$repo"; before="$OUTPUT"
  write_code_doc "$repo" "c4-code-scratch.md" '| `Whatever` | entity | 1 |'
  git_commit_all "$repo"
  run_hash "$repo"; after="$OUTPUT"
  [ "$before" != "$after" ] && _ok || _no "expected a committed new Terms section to change the hash"

t "editing content OUTSIDE the ## Terms section does not change the hash"
  repo=$(mk_c4_repo)
  write_code_doc "$repo" "c4-code-billing.md" '| `Customer` | entity | 3 |'
  git_commit_all "$repo"
  run_hash "$repo"; before="$OUTPUT"
  sed -i 's/irrelevant/CHANGED THE OVERVIEW/' "$repo/.sparkle/c4/code/c4-code-billing.md"
  git_commit_all "$repo"
  run_hash "$repo"; after="$OUTPUT"
  [ "$before" = "$after" ] && _ok || _no "a change outside ## Terms should not move the hash: '$before' vs '$after'"

t "editing content INSIDE the ## Terms section changes the hash"
  repo=$(mk_c4_repo)
  write_code_doc "$repo" "c4-code-billing.md" '| `Customer` | entity | 3 |'
  git_commit_all "$repo"
  run_hash "$repo"; before="$OUTPUT"
  write_code_doc "$repo" "c4-code-billing.md" '| `Customer` | entity | 4 |'
  git_commit_all "$repo"
  run_hash "$repo"; after="$OUTPUT"
  [ "$before" != "$after" ] && _ok || _no "a change inside ## Terms should move the hash"

t "component docs' ## Glossary (Bounded Context) section is included too"
  repo=$(mk_c4_repo)
  run_hash "$repo"; before="$OUTPUT"
  write_component_doc "$repo" "c4-component-billing.md" '| `Order` | fulfillment | Shipping order |'
  git_commit_all "$repo"
  run_hash "$repo"; after="$OUTPUT"
  [ "$before" != "$after" ] && _ok || _no "expected a committed component Glossary section to change the hash"

# --- bug hunt 2026-09-27 (ROADMAP.md Phase 86) --------------------------------

# hasher_path <tool>... — a PATH holding git, awk, cut, dirname and the named
# hash tools, and NOT sha256sum (the macOS shape). Symlinks, so every tool is
# the host's own binary.
#
# Git Bash: `ln -s` makes a copy, and a Windows program looks for its DLLs in
# its own directory and then on PATH, which here holds only this directory.
# So every copied tool exited 127 before the hash code ran. The DLLs ldd names
# are linked in beside them. Elsewhere ldd names no .dll, and this adds nothing.
hasher_path() {
  local d t p dll
  d=$(mktemp -d "$TEST_TMP/bin.XXXXXX")
  for t in git awk cut dirname "$@"; do
    p=$(command -v "$t" 2>/dev/null) || continue
    ln -s "$p" "$d/$t"
    command -v ldd >/dev/null 2>&1 || continue
    while IFS= read -r dll; do
      [ -e "$d/${dll##*/}" ] || ln -s "$dll" "$d/"
    done < <(ldd "$p" 2>/dev/null | awk '$3 ~ /\.dll$/ && tolower($3) !~ /windows|system32/ { print $3 }')
  done
  printf '%s' "$d"
}

E74=e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855
R74=$(mk_c4_repo)
write_code_doc "$R74" c4-code-a.md "- \`Order\` (entity)"
git_commit_all "$R74"
bash "$GLOSSARY_HASH" "$R74" > "$TEST_TMP/h74.expected" 2>/dev/null

if command -v shasum >/dev/null 2>&1; then
t "BUG-74: with no sha256sum, shasum produces the SAME digest"
  P74=$(hasher_path shasum)
  OUTPUT=$(PATH="$P74" "$BASH" "$GLOSSARY_HASH" "$R74" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "$(cat "$TEST_TMP/h74.expected")"
fi

if command -v openssl >/dev/null 2>&1; then
t "BUG-74: with only openssl, the digest is still the same"
  P74b=$(hasher_path openssl)
  OUTPUT=$(PATH="$P74b" "$BASH" "$GLOSSARY_HASH" "$R74" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "$(cat "$TEST_TMP/h74.expected")"
fi

t "BUG-74: with no hash tool at all, exit 2 — never an empty digest"
  P74c=$(hasher_path)
  OUTPUT=$(PATH="$P74c" "$BASH" "$GLOSSARY_HASH" "$R74" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "no sha256 tool"

t "BUG-74 control: the default path still prints the known empty-input digest"
  R74e=$(mk_c4_repo)
  run_hash "$R74e"
  expect_exit 0
  expect_out "$E74"

# === Bug-hunt regression cases ============================================
# Moved here from tests/bug-hunt/ (ROADMAP.md Phase 54). Each BUG-id is a
# defect from the 2026-08-28 or 2026-09-26 bug hunt, fixed and recorded in
# CHANGELOG.md; each case keeps the control beside it.

# ---------------------------------------------------------------------------
# BUG-05  glossary-hash.sh — FIXED, kept as a regression test
#
# The file list came from `git ls-files`, which C-quotes non-ASCII paths, and
# the quoted string was then handed to awk as a filename. awk could not open it,
# the error was swallowed, and the document's Terms contributed NOTHING to the
# digest. The hash is the staleness signal doctor's glossary-staleness check reads, so a glossary
# that WAS stale reported fresh -- the check disappearing rather than failing.
#
# The list is now read `-z` NUL-terminated.
# ---------------------------------------------------------------------------

t "BUG-05: adding a non-ASCII c4 doc with new terms changes the glossary hash"
  repo=$(mk_repo "glossary")
  mkdir -p "$repo/.sparkle/c4/code"
  printf '## Terms\n- alpha\n' > "$repo/.sparkle/c4/code/c4-code-plain.md"
  git -C "$repo" add -A >/dev/null 2>&1
  git -C "$repo" commit -qm "first c4 doc" >/dev/null 2>&1
  before=$(bash "$GLOSSARY_HASH" "$repo" 2>/dev/null)

  printf '## Terms\n- brand-new-term\n' > "$repo/.sparkle/c4/code/c4-code-café.md"
  git -C "$repo" add -A >/dev/null 2>&1
  git -C "$repo" commit -qm "second c4 doc" >/dev/null 2>&1
  after=$(bash "$GLOSSARY_HASH" "$repo" 2>/dev/null)

  if [ "$before" != "$after" ]; then
    STATUS=0
  else
    STATUS=1
  fi
  OUTPUT="before=$before after=$after"
  expect_exit 0

t "BUG-05 control: an ASCII c4 doc with new terms does change the hash"
  repo=$(mk_repo "glossary2")
  mkdir -p "$repo/.sparkle/c4/code"
  printf '## Terms\n- alpha\n' > "$repo/.sparkle/c4/code/c4-code-plain.md"
  git -C "$repo" add -A >/dev/null 2>&1
  git -C "$repo" commit -qm "first c4 doc" >/dev/null 2>&1
  before=$(bash "$GLOSSARY_HASH" "$repo" 2>/dev/null)

  printf '## Terms\n- brand-new-term\n' > "$repo/.sparkle/c4/code/c4-code-cafe.md"
  git -C "$repo" add -A >/dev/null 2>&1
  git -C "$repo" commit -qm "second c4 doc" >/dev/null 2>&1
  after=$(bash "$GLOSSARY_HASH" "$repo" 2>/dev/null)

  [ "$before" != "$after" ] && STATUS=0 || STATUS=1
  OUTPUT="before=$before after=$after"
  expect_exit 0

# --- bug hunt 2026-11-06 (area C) ---------------------------------------------------------
# BUG-211: extract_section() found a section with `$0 == "## Terms"`, so a CRLF c4 doc's
# "## Terms\r" never matched on Linux and the doc added nothing to the digest: editing its
# terms left terms_input_hash unchanged and doctor's glossary-staleness check read a stale glossary as fresh.
# glossary-lint.sh had the same defect (BUG-73). Git Bash's gawk strips CR as it reads, so the
# cases run awk through a shim setting BINMODE=3 (gawk's raw mode; mawk and Linux gawk ignore
# it), which gives the Linux reading on both platforms.

GHASH="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/glossary-hash.sh"
REAL_AWK=$(command -v awk)
AWKSHIM="$TEST_TMP/awkshim"
mkdir -p "$AWKSHIM"
printf '#!/usr/bin/env bash\nexec "%s" -v BINMODE=3 "$@"\n' "$REAL_AWK" > "$AWKSHIM/awk"
chmod +x "$AWKSHIM/awk"

# crlf_doc <repo> <term> -- commits a CRLF c4-code doc whose ## Terms lists <term>.
crlf_doc() {
  mkdir -p "$1/.sparkle/c4/code"
  printf '# c4-code-billing\r\n\r\n## Terms\r\n\r\n| Term |\r\n|---|\r\n| `%s` |\r\n\r\n## Notes\r\n\r\nnone\r\n' "$2" > "$1/.sparkle/c4/code/c4-code-billing.md"
  git -C "$1" add -A && git -C "$1" commit -qm "c4 $2"
}

t "BUG-211: editing a CRLF c4 doc's Terms changes the glossary hash"
  r=$(mk_repo ghash)
  crlf_doc "$r" Customer
  h1=$(PATH="$AWKSHIM:$PATH" bash "$GHASH" "$r")
  crlf_doc "$r" Client
  h2=$(PATH="$AWKSHIM:$PATH" bash "$GHASH" "$r")
  STATUS=0; OUTPUT="before=$h1 after=$h2"
  if [ -n "$h1" ] && [ "$h1" != "$h2" ]; then _ok; else _no "the hash did not move when the terms changed" "$OUTPUT"; fi

t "BUG-211: a CRLF doc and the same doc in LF hash the same"
  r=$(mk_repo ghash)
  crlf_doc "$r" Customer
  h1=$(PATH="$AWKSHIM:$PATH" bash "$GHASH" "$r")
  tr -d '\r' < "$r/.sparkle/c4/code/c4-code-billing.md" > "$TEST_TMP/lf.md"
  mv "$TEST_TMP/lf.md" "$r/.sparkle/c4/code/c4-code-billing.md"
  git -C "$r" add -A && git -C "$r" commit -qm lf
  h2=$(PATH="$AWKSHIM:$PATH" bash "$GHASH" "$r")
  STATUS=0; OUTPUT="crlf=$h1 lf=$h2"
  if [ -n "$h1" ] && [ "$h1" = "$h2" ]; then _ok; else _no "line endings changed the hash" "$OUTPUT"; fi

t "BUG-211 control: editing an LF c4 doc's Terms changes the glossary hash"
  r=$(mk_repo ghash)
  mkdir -p "$r/.sparkle/c4/code"
  printf '# c4\n\n## Terms\n\n| `Customer` |\n' > "$r/.sparkle/c4/code/c4-code-billing.md"
  git -C "$r" add -A && git -C "$r" commit -qm c4
  h1=$(PATH="$AWKSHIM:$PATH" bash "$GHASH" "$r")
  printf '# c4\n\n## Terms\n\n| `Client` |\n' > "$r/.sparkle/c4/code/c4-code-billing.md"
  git -C "$r" add -A && git -C "$r" commit -qm c4
  h2=$(PATH="$AWKSHIM:$PATH" bash "$GHASH" "$r")
  STATUS=0; OUTPUT="before=$h1 after=$h2"
  if [ -n "$h1" ] && [ "$h1" != "$h2" ]; then _ok; else _no "the hash did not move" "$OUTPUT"; fi
