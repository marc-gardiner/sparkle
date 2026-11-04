#!/usr/bin/env bash
# Tests for scripts/quality-lenses.sh, the stopgap loader that tells the standards agent which
# lenses to read (ROADMAP.md Phase 87, Wave 2 item 6; docs/quality-programme-design.md § 16).
#
# The promise: a project with no quality.md gets exactly the lenses the agent applied before
# they were cut out of it, a project's quality.md can turn one off or down to advise, and the
# agent never decides for itself. Most cases run against the REAL registry and topology check;
# the surface cases use a throwaway plugin root, because no lens yet belongs to a dimension
# that applies to only some surfaces.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
LOADER="$REPO_ROOT/scripts/quality-lenses.sh"
TAB=$(printf '\t')

# The lenses an unmodified project loads today, in registry order.
DEFAULT_LENSES="context/lenses/observability.md context/lenses/code-security.md context/lenses/naming-glossary.md context/lenses/process-integrity.md"

# in_empty_project <loader> [args] -- run a loader from a directory with no .sparkle/quality.md.
in_empty_project() {
  local d; d=$(mktemp -d "$TEST_TMP/proj.XXXXXX")
  OUTPUT=$(cd "$d" && bash "$@" 2>&1); STATUS=$?
}

# mk_quality <entries> -- a quality.md whose dimensions: list holds <entries>. Sets QF.
mk_quality() {
  QF="$TEST_TMP/quality-$RANDOM$RANDOM.md"
  printf '# Quality\n\n```yaml\ndimensions:\n%s\n```\n' "$1" > "$QF"
}

# loaded -- the lens paths OUTPUT lists as `load`, space-separated, in order.
loaded() { printf '%s\n' "$OUTPUT" | awk -F'\t' '$1 == "load" { printf "%s%s", s, $2; s = " " }'; }

# --- usage ---------------------------------------------------------------------------------

t "usage: an override flag is refused"
  run_cmd bash "$LOADER" --skip-security
  expect_exit 2
  expect_out "no override flags"

t "usage: --quality with no path exits 2"
  run_cmd bash "$LOADER" --quality
  expect_exit 2
  expect_out "--quality takes"

t "usage: a --quality file that does not exist exits 2, never the defaults"
  run_cmd bash "$LOADER" --quality "$TEST_TMP/no-such-quality.md"
  expect_exit 2
  expect_out "not found"

# --- the default topology ------------------------------------------------------------------

t "default: with no quality.md, exactly today's four lenses load, in registry order"
  in_empty_project "$LOADER"
  expect_exit 0
  [ "$(loaded)" = "$DEFAULT_LENSES" ] && _ok || _no "loaded [$(loaded)], expected [$DEFAULT_LENSES]" "$OUTPUT"
  expect_out "load${TAB}context/lenses/code-security.md${TAB}code-security${TAB}enforce${TAB}applies always"
  expect_no_out "skip"

t "default: only lens files are listed, never the other checkers"
  in_empty_project "$LOADER"
  expect_no_out "observability-checklist.md"
  expect_no_out "glossary-lint.sh"
  expect_no_out "build-standards-agent.md"

t "default: every lens file on disk is a checker the registry names, so none is orphaned"
  in_empty_project "$LOADER"
  bad=""
  for f in "$REPO_ROOT"/context/lenses/*.md; do
    rel="context/lenses/${f##*/}"
    grep -qF "$rel" "$REPO_ROOT/context/quality-registry.yaml" || bad="$bad $rel"
  done
  [ -z "$bad" ] && _ok || _no "lens files no registry entry names:$bad"

# --- the project's topology ----------------------------------------------------------------

t "topology: a dimension set off is skipped, with its mode, and the rest still load"
  mk_quality '  - id: observability
    mode: off'
  run_cmd bash "$LOADER" --quality "$QF"
  expect_exit 0
  expect_out "skip${TAB}context/lenses/observability.md${TAB}observability${TAB}off${TAB}the topology sets it off"
  [ "$(loaded)" = "context/lenses/code-security.md context/lenses/naming-glossary.md context/lenses/process-integrity.md" ] \
    && _ok || _no "loaded [$(loaded)]" "$OUTPUT"

t "topology: n/a is skipped, its reason kept"
  mk_quality '  - id: observability
    mode: "n/a — a CLI with no service code"'
  run_cmd bash "$LOADER" --quality "$QF"
  expect_exit 0
  expect_out "skip${TAB}context/lenses/observability.md${TAB}observability${TAB}n/a${TAB}the topology sets it n/a — a CLI with no service code"

t "topology: advise still loads, and the line says advise so the agent never blocks on it"
  mk_quality '  - id: naming-glossary
    mode: advise'
  run_cmd bash "$LOADER" --quality "$QF"
  expect_exit 0
  expect_out "load${TAB}context/lenses/naming-glossary.md${TAB}naming-glossary${TAB}advise${TAB}"

t "topology: a quality.md that fails its own check exits 1 and lists nothing"
  mk_quality '  - id: speed
    mode: enforce'
  OUT=$(bash "$LOADER" --quality "$QF" 2>/dev/null); STATUS=$?
  expect_exit 1
  [ -z "$OUT" ] && _ok || _no "listed lenses from a topology that fails its check" "$OUT"

t "topology: the default .sparkle/quality.md in the current directory is read"
  mk_quality '  - id: code-security
    mode: off'
  d=$(mktemp -d "$TEST_TMP/proj.XXXXXX"); mkdir -p "$d/.sparkle"; cp "$QF" "$d/.sparkle/quality.md"
  OUTPUT=$(cd "$d" && bash "$LOADER" 2>&1); STATUS=$?
  expect_exit 0
  expect_out "skip${TAB}context/lenses/code-security.md${TAB}code-security${TAB}off"

# --- surfaces (Wave 0 § 7), on a throwaway plugin root -------------------------------------
#
# Until the surface facts are wired in (item 6b), a lens for a dimension that applies only to
# some surfaces fails closed for a security dimension and open for any other.

mk_root() {
  local d
  d=$(mktemp -d "$TEST_TMP/root.XXXXXX")
  mkdir -p "$d/context/lenses" "$d/scripts/lib"
  cp "$REPO_ROOT/context/canonical-taxonomy.md" "$d/context/"
  tr -d '\r' < "$REPO_ROOT/context/quality-registry.yaml" > "$d/context/quality-registry.yaml"
  cp "$REPO_ROOT/scripts/quality-lenses.sh" "$REPO_ROOT/scripts/quality-topology-check.sh" "$d/scripts/"
  cp "$REPO_ROOT"/scripts/lib/* "$d/scripts/lib/"
  printf '%s' "$d"
}

t "surface: a security lens that applies to some surfaces loads (fails closed)"
  R=$(mk_root)
  sed -i 's|    checker: \[context/api-rest-requirements.md, context/api-graphql-requirements.md\]|    checker: [context/lenses/api-security.md]|' "$R/context/quality-registry.yaml"
  touch "$R/context/lenses/api-security.md"
  mk_quality '  - id: api-security
    mode: enforce'
  in_empty_project "$R/scripts/quality-lenses.sh" --quality "$QF"
  expect_exit 0
  expect_out "load${TAB}context/lenses/api-security.md${TAB}api-security${TAB}enforce${TAB}applies to api; surface not checked yet, and a security dimension fails closed"

t "surface: any other lens that applies to some surfaces is skipped (fails open), and says why"
  R=$(mk_root)
  awk '/^  - id: usability$/ { u = 1 } u && /^    checker:/ { print "    checker: [context/lenses/usability.md]"; u = 0; next } { print }' \
    "$R/context/quality-registry.yaml" > "$R/r.new" && mv "$R/r.new" "$R/context/quality-registry.yaml"
  touch "$R/context/lenses/usability.md"
  mk_quality '  - id: usability
    mode: advise'
  in_empty_project "$R/scripts/quality-lenses.sh" --quality "$QF"
  expect_exit 0
  expect_out "skip${TAB}context/lenses/usability.md${TAB}usability${TAB}advise${TAB}applies to ui; surface not checked yet, and a non-security dimension fails open"
