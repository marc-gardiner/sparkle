#!/usr/bin/env bash
# Tests for scripts/quality-registry-check.sh, the Tier 0 validator of the quality registry
# (context/quality-registry.yaml, ROADMAP.md Phase 87, Wave 2 item 2).
#
# The registry is the list of every quality dimension Sparkle knows: what each one asks, what
# checks it, and what an unmodified project gets. Nothing reads it at run time yet (Wave 2
# item 3 is the first reader), so a broken entry would sit there unnoticed until then. The
# validator is what stops that.
#
# Fixtures are copies of the real registry and taxonomy in a throwaway root, with one thing
# broken per case. The last block runs against the real repo, and cross-checks the registry
# against tests/quality/default-gates.tsv (Wave 2 item 1): the gates an unmodified project
# runs today must be exactly the checkers of the dimensions the registry enforces by default.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
CHECK_SH="$REPO_ROOT/scripts/quality-registry-check.sh"
PARSE_AWK="$REPO_ROOT/scripts/lib/quality-registry-parse.awk"
REGISTRY="$REPO_ROOT/context/quality-registry.yaml"
GATES_TSV="$REPO_ROOT/tests/quality/default-gates.tsv"

# The default topology, docs/quality-programme-design.md § The dimension list: the fourteen enforced dimensions
# (six of the original seven; api-security and llm-security since Wave 2 item 6b; the six
# code-quality lenses whose section could block, since 6c, § The standards agent's lenses) and the four advised ones (the
# two sections that only raised Major, naming-glossary since § One setting for naming, and testability). Pinned here as literals
# on purpose: the registry is what is under test.
DEFAULT_ENFORCE="api-security code-security documentation-accuracy fault-tolerance functional-completeness functional-correctness llm-security observability operability process-integrity regression-safety resource-use structure-drift test-effectiveness"
DEFAULT_ADVISE="code-smells naming-glossary readability-complexity testability"
# Phase 64's five, which the registry adds as default entries, each naming its standard.
PHASE64_FIVE="accessibility api-security availability-slo latency llm-security"

run_check() { run_cmd bash "$CHECK_SH" "$@"; }

# The real registry's fields, read once through the shared parser: CHECKER_OF[id],
# MODE_OF[id], STANDARD_OF[id], and ALL_CHECKERS (every checker path, one per line). Read
# once because each subprocess is slow under Git Bash on Windows.
declare -A CHECKER_OF MODE_OF STANDARD_OF
while IFS=$'\t' read -r id checker mode std; do
  CHECKER_OF[$id]="$checker"; MODE_OF[$id]="$mode"; STANDARD_OF[$id]="$std"
done < <(awk -f "$PARSE_AWK" "$REGISTRY" | awk -F'\t' '
  $1 == "F" { v[$2, $4] = $5; if ($2 > n) n = $2 }
  END { for (i = 1; i <= n; i++) print v[i, "id"] "\t" v[i, "checker"] "\t" v[i, "default_mode"] "\t" v[i, "default_standard"] }')
ALL_CHECKERS=$(for id in "${!CHECKER_OF[@]}"; do printf '%s\n' "${CHECKER_OF[$id]}"; done |
  tr -d '[]' | tr ',' '\n' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' | grep -v '^$' | sort -u)

# list_items <inline-list> -- one item per line; nothing for []. Pure bash.
list_items() {
  local v="$1" p parts
  v="${v#[}"; v="${v%]}"
  IFS=',' read -ra parts <<< "$v"
  for p in "${parts[@]}"; do
    p="${p#"${p%%[![:space:]]*}"}"; p="${p%"${p##*[![:space:]]}"}"
    [ -n "$p" ] && printf '%s\n' "$p"
  done
  return 0
}

# mk_root -- a throwaway plugin root: the real taxonomy and registry, and an empty file at
# every checker path the registry names, so a case breaks exactly one thing.
mk_root() {
  local d
  d=$(mktemp -d "$TEST_TMP/root.XXXXXX")
  mkdir -p "$d/context"
  cp "$REPO_ROOT/context/canonical-taxonomy.md" "$d/context/"
  tr -d '\r' < "$REGISTRY" > "$d/context/quality-registry.yaml"
  # shellcheck disable=SC2046,SC2086  # ALL_CHECKERS is one path per line, none with a space
  ( cd "$d" && mkdir -p $(printf '%s\n' "$ALL_CHECKERS" | sed 's|/[^/]*$||' | sort -u) && touch $ALL_CHECKERS )
  printf '%s' "$d"
}

# edit <root> [awk -v options] <awk program> -- rewrite the root's registry through awk. An
# awk that fails leaves the registry as it was, so a broken helper cannot pass for a broken file.
edit() {
  local f="$1/context/quality-registry.yaml"
  shift
  awk "$@" "$f" > "$f.new" && mv "$f.new" "$f" || { echo "edit: awk failed" >&2; rm -f "$f.new"; }
}

# set_field <root> <id> <key> <new value> -- replace one field of one entry.
set_field() {
  edit "$1" -v id="$2" -v k="$3" -v nv="$4" '
    /^  - id: / { cur = $3 }
    cur == id && $0 ~ ("^    " k ":") { print "    " k ": " nv; next }
    cur == id && $0 ~ ("^  - " k ":") { print "  - " k ": " nv; next }
    { print }'
}

# drop_field <root> <id> <key>
drop_field() {
  edit "$1" -v id="$2" -v k="$3" '
    /^  - id: / { cur = $3 }
    cur == id && $0 ~ ("^    " k ":") { next }
    { print }'
}

# add_field <root> <id> <line> -- append a field line to one entry, after its id line.
add_field() {
  edit "$1" -v id="$2" -v l="$3" '
    { print }
    /^  - id: / && $3 == id { print "    " l }'
}

# drop_entry <root> <id>
drop_entry() {
  edit "$1" -v id="$2" '
    /^  - id: / { skip = ($3 == id) }
    /^[^ ]/ { skip = 0 }
    !skip { print }'
}

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: a root that is not a directory exits 2"
  run_check "$TEST_TMP/no-such-root"
  expect_exit 2
  expect_out "not a directory"

t "usage: a root with no registry exits 2"
  empty=$(mktemp -d "$TEST_TMP/empty.XXXXXX")
  mkdir -p "$empty/context"
  cp "$REPO_ROOT/context/canonical-taxonomy.md" "$empty/context/"
  run_check "$empty"
  expect_exit 2
  expect_out "registry not found"

t "usage: a taxonomy with no quality section exits 2, not a pass over empty sets"
  R=$(mk_root)
  awk '/^## `taxonomy:\/\/QUALITY_DIMENSIONS`/ { skip = 1; next } /^## / { skip = 0 } !skip' \
    "$R/context/canonical-taxonomy.md" > "$R/t.md" && mv "$R/t.md" "$R/context/canonical-taxonomy.md"
  run_check "$R"
  expect_exit 2
  expect_out "parsed zero entries"

t "usage: an override flag is refused"
  run_check --skip "$REPO_ROOT"
  expect_exit 2
  expect_out "no override flags"

# ---------------------------------------------------------------------------
# Control: an untouched copy passes
# ---------------------------------------------------------------------------

t "control: a copy of the real registry passes"
  R=$(mk_root)
  run_check "$R"
  expect_exit 0
  expect_out "VERDICT: PASS"

# ---------------------------------------------------------------------------
# The four checks the roadmap names
# ---------------------------------------------------------------------------

t "checker: a checker path that does not exist fails, naming it"
  R=$(mk_root)
  rm "$R/scripts/glossary-lint.sh"
  run_check "$R"
  expect_exit 1
  expect_out "FAIL  checker"
  expect_out "scripts/glossary-lint.sh does not exist"

t "id: a repeated id fails"
  R=$(mk_root)
  set_field "$R" functional-completeness id functional-correctness
  run_check "$R"
  expect_exit 1
  expect_out "FAIL  id"
  expect_out "functional-correctness appears twice"

t "shared: one checker claimed by two dimensions fails, naming both"
  R=$(mk_root)
  set_field "$R" readability-complexity checker "[scripts/glossary-lint.sh]"
  run_check "$R"
  expect_exit 1
  expect_out "FAIL  shared"
  expect_out "scripts/glossary-lint.sh"
  expect_out "naming-glossary"
  expect_out "readability-complexity"

t "fallback: two entries both claiming to be the fallback fail"
  R=$(mk_root)
  add_field "$R" code-security "fallback: true"
  add_field "$R" readability-complexity "fallback: true"
  run_check "$R"
  expect_exit 1
  expect_out "FAIL  fallback"
  expect_out "code-security"
  expect_out "readability-complexity"

t "fallback: control, one fallback passes"
  R=$(mk_root)
  add_field "$R" code-security "fallback: true"
  run_check "$R"
  expect_exit 0

t "fallback: control, fallback: false on several entries passes"
  R=$(mk_root)
  add_field "$R" code-security "fallback: false"
  add_field "$R" readability-complexity "fallback: false"
  run_check "$R"
  expect_exit 0

t "values: fallback is true or false, nothing else"
  R=$(mk_root)
  add_field "$R" code-security "fallback: yes"
  run_check "$R"
  expect_exit 1
  expect_out "fallback"

# ---------------------------------------------------------------------------
# Closed sets
# ---------------------------------------------------------------------------

t "id: an id outside the closed set fails"
  R=$(mk_root)
  set_field "$R" latency id speed
  run_check "$R"
  expect_exit 1
  expect_out "FAIL  id"
  expect_out "unknown id 'speed'"

t "id: a closed-set id with no entry fails"
  R=$(mk_root)
  drop_entry "$R" safety
  run_check "$R"
  expect_exit 1
  expect_out "FAIL  id"
  expect_out "no entry for safety"

t "family: a family outside the closed set fails"
  R=$(mk_root)
  set_field "$R" latency family speedy
  run_check "$R"
  expect_exit 1
  expect_out "FAIL  family"
  expect_out "unknown family 'speedy'"

t "family: a real family the id does not sit under fails"
  R=$(mk_root)
  set_field "$R" latency family stays-up
  run_check "$R"
  expect_exit 1
  expect_out "FAIL  family"
  expect_out "latency sits under performs-and-scales"

for pair in "evidence:opinion" "default_mode:maybe" "cadence:hourly" "unit:seconds" "direction:up"; do
  k="${pair%%:*}"; v="${pair#*:}"
  t "values: an unknown $k fails"
    R=$(mk_root)
    set_field "$R" naming-glossary "$k" "$v"
    run_check "$R"
    expect_exit 1
    expect_out "FAIL  values"
    expect_out "$k '$v'"
done

t "values: an unknown applies_when surface fails"
  R=$(mk_root)
  set_field "$R" latency applies_when "[ui, desktop]"
  run_check "$R"
  expect_exit 1
  expect_out "applies_when 'desktop'"

t "values: always beside another surface fails"
  R=$(mk_root)
  set_field "$R" latency applies_when "[always, ui]"
  run_check "$R"
  expect_exit 1
  expect_out "always stands alone"

t "values: an empty applies_when fails"
  R=$(mk_root)
  set_field "$R" latency applies_when "[]"
  run_check "$R"
  expect_exit 1
  expect_out "applies_when"

t "values: applies_when that is not an inline list fails"
  R=$(mk_root)
  set_field "$R" latency applies_when "ui"
  run_check "$R"
  expect_exit 1
  expect_out "inline [list]"

t "values: a checker that is not an inline list fails"
  R=$(mk_root)
  set_field "$R" naming-glossary checker "scripts/glossary-lint.sh"
  run_check "$R"
  expect_exit 1
  expect_out "inline [list]"

t "values: unit, threshold and direction are set together or not at all"
  R=$(mk_root)
  set_field "$R" naming-glossary threshold '""'
  run_check "$R"
  expect_exit 1
  expect_out "set together"

t "values: default_standard 'none' with no reason fails"
  R=$(mk_root)
  set_field "$R" naming-glossary default_standard '"none"'
  run_check "$R"
  expect_exit 1
  expect_out "none — <reason>"

t "values: an empty default_standard fails"
  R=$(mk_root)
  set_field "$R" naming-glossary default_standard '""'
  run_check "$R"
  expect_exit 1
  expect_out "default_standard is empty"

t "values: an empty asks fails"
  R=$(mk_root)
  set_field "$R" naming-glossary asks '""'
  run_check "$R"
  expect_exit 1
  expect_out "asks"

# ---------------------------------------------------------------------------
# Shape and fields
# ---------------------------------------------------------------------------

t "shape: a line the parser cannot read fails, with its line number"
  R=$(mk_root)
  edit "$R" '{ print } /^  - id: latency$/ { print "  family stays-up" }'
  run_check "$R"
  expect_exit 1
  expect_out "FAIL  shape"

t "shape: a file with no dimensions: list fails"
  R=$(mk_root)
  printf '# nothing\n' > "$R/context/quality-registry.yaml"
  run_check "$R"
  expect_exit 1
  expect_out "no 'dimensions:' list"

t "fields: a missing field fails, naming it"
  R=$(mk_root)
  drop_field "$R" latency cadence
  run_check "$R"
  expect_exit 1
  expect_out "FAIL  fields"
  expect_out "latency: no cadence"

t "fields: an unknown field fails"
  R=$(mk_root)
  add_field "$R" latency "owner: marc"
  run_check "$R"
  expect_exit 1
  expect_out "unknown field 'owner'"

t "fields: a field written twice fails"
  R=$(mk_root)
  add_field "$R" latency "cadence: nightly"
  run_check "$R"
  expect_exit 1
  expect_out "appears twice"

t "enforce: an enforced dimension with no checker fails"
  R=$(mk_root)
  set_field "$R" availability-slo default_mode enforce
  run_check "$R"
  expect_exit 1
  expect_out "FAIL  enforce"
  expect_out "availability-slo"

# ---------------------------------------------------------------------------
# The real registry
# ---------------------------------------------------------------------------

t "real repo: the registry passes its validator"
  run_check "$REPO_ROOT"
  expect_exit 0
  expect_out "53 dimension(s)"
  expect_out "VERDICT: PASS"

t "real repo: the default enforce set is exactly the fourteen"
  got=$(for id in "${!MODE_OF[@]}"; do [ "${MODE_OF[$id]}" = enforce ] && echo "$id"; done | sort | tr '\n' ' ')
  if [ "${got% }" = "$DEFAULT_ENFORCE" ]; then _ok
  else _no "default_mode: enforce on [${got% }], the default topology is [$DEFAULT_ENFORCE]"; fi

t "real repo: the default advise set is exactly the two whose section only raised Major (§ The standards agent's lenses), naming-glossary (§ One setting for naming) and testability"
  got=$(for id in "${!MODE_OF[@]}"; do [ "${MODE_OF[$id]}" = advise ] && echo "$id"; done | sort | tr '\n' ' ')
  if [ "${got% }" = "$DEFAULT_ADVISE" ]; then _ok
  else _no "default_mode: advise on [${got% }], expected [$DEFAULT_ADVISE]"; fi

t "real repo: every dimension on by default lists its own lens, or a gate that is not a lens"
  bad=""
  for id in $DEFAULT_ENFORCE $DEFAULT_ADVISE; do
    [ -f "$REPO_ROOT/context/lenses/$id.md" ] || continue
    list_items "${CHECKER_OF[$id]:-}" | grep -qxF "context/lenses/$id.md" || bad="$bad $id"
  done
  if [ -z "$bad" ]; then _ok; else _no "a lens file exists for these, and their checker list does not name it:$bad"; fi

t "real repo: Phase 64's five each name a pinned standard, not none"
  bad=""
  for id in $PHASE64_FIVE; do
    case "${STANDARD_OF[$id]:-}" in ""|none*) bad="$bad $id(none)" ;; *[0-9]*) ;; *) bad="$bad $id(no version)" ;; esac
  done
  if [ -z "$bad" ]; then _ok; else _no "standard missing or unpinned:$bad"; fi

# The cross-check with Wave 2 item 1. A gate there is pinned to one dimension; it must be a
# checker of that dimension here. And every checker of an enforced dimension must be a pinned
# gate, so the two lists cannot drift apart in either direction.
# A gate may carry its call's arguments after its path (`scripts/x.sh . <slug> verify`); the path
# is the checker.
PINNED=$(tr -d '\r' < "$GATES_TSV" | grep -v '^#' | grep -v '^[[:space:]]*$' | awk -F'\t' '{ split($2, g, " "); print $1 "\t" g[1] }' | sort -u)

t "cross-check: every pinned gate is a checker of the dimension it is pinned to"
  bad=""
  while IFS=$'\t' read -r dim gate; do
    case " $(list_items "${CHECKER_OF[$dim]:-}" | tr '\n' ' ')" in *" $gate "*) continue ;; esac
    bad="$bad
  $gate is pinned to $dim, and is not in its checker list"
  done <<< "$PINNED"
  if [ -z "$bad" ]; then _ok; else _no "registry and default-gates.tsv disagree" "$bad"; fi

t "cross-check: every checker of an enforced dimension is a pinned gate of it"
  bad=""
  for id in "${!MODE_OF[@]}"; do
    [ "${MODE_OF[$id]}" = enforce ] || continue
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      case "
$PINNED
" in *"
$id	$p
"*) continue ;; esac
      bad="$bad
  $id names $p as a checker, and default-gates.tsv does not pin it"
    done < <(list_items "${CHECKER_OF[$id]}")
  done
  if [ -z "$bad" ]; then _ok; else _no "registry and default-gates.tsv disagree" "$bad"; fi

# === Bug-hunt regression cases ============================================
# Bug hunt 2026-11-06, area B. Each BUG-id was a defect, fixed and recorded in CHANGELOG.md;
# each case keeps the control beside it.

# --- BUG-156 (the registry side) -------------------------------------------------------
# The shared parser now reads `dimensions: []` as a present, empty list (BUG-156, tested in
# quality-topology-check.test.sh). The registry must still have entries: the `shape` check fails an empty one.

t "BUG-156 control: a registry whose list is 'dimensions: []' still fails the shape check"
  R=$(mk_root)
  printf 'dimensions: []\n' > "$R/context/quality-registry.yaml"
  run_check "$R"
  expect_exit 1
  expect_out "FAIL  shape"
