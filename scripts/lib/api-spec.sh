# shellcheck shell=bash
# What scripts/api-spec-lint.sh, scripts/api-breaking.sh and scripts/quality-ci.sh share about a
# project's OpenAPI documents (ROADMAP.md Phase 91; docs/quality-programme-design.md § API design conformance).
# Sourced, not run.
#
# An OpenAPI document is found by the root field the specification requires, never by its name:
# ASP.NET Core's build-time generation names the file after the project (MyApi.json), so a name
# rule would miss it. API_SPEC_OAS_ERE is templates/sparkle-probe.sh's oas_re, the same two
# lines: the probe is copied into a project and runs alone, so it cannot source this file.
# tests/scripts/api-spec-lint.test.sh fails when the two differ.

# shellcheck disable=SC2034  # read by the scripts that source this file
API_SPEC_OAS_ERE="^(openapi:[[:space:]]*['\"]?3\.|swagger:[[:space:]]*['\"]?2\.0)"
API_SPEC_OAS_ERE="$API_SPEC_OAS_ERE|^(\{[[:space:]]*|[[:space:]]{0,4})\"(openapi\"[[:space:]]*:[[:space:]]*\"3\.|swagger\"[[:space:]]*:[[:space:]]*\"2\.0\")"

# The tools, pinned for the generated CI. Build's verifier runs whatever the project installed.
#   Spectral CLI   https://www.npmjs.com/package/@stoplight/spectral-cli (6.17.0, 2026-10-01)
#   oasdiff        https://github.com/oasdiff/oasdiff/releases (v1.34.1, 2026-10-21)
# shellcheck disable=SC2034
API_SPEC_SPECTRAL_PKG="@stoplight/spectral-cli@6.17.0"
# shellcheck disable=SC2034
API_SPEC_OASDIFF_MOD="github.com/oasdiff/oasdiff@v1.34.1"

# The ruleset names Spectral looks for in the working directory when --ruleset is not given
# (https://github.com/stoplightio/spectral/blob/develop/docs/guides/2-cli.md). Sparkle always
# passes the one it found, so no other ruleset is ever used.
API_SPEC_RULESETS=(.spectral.yaml .spectral.yml .spectral.json .spectral.js)

# api_spec_is_doc <file> -- true when the file's first 4 KB carry the OpenAPI root field.
api_spec_is_doc() {
  # CR-480: a YAML document saved with a UTF-8 byte-order mark opens with those three bytes, which
  # would sit in front of the anchored root field.
  head -c 4096 "$1" 2>/dev/null | LC_ALL=C sed $'1s/^\xEF\xBB\xBF//' | grep -qE "$API_SPEC_OAS_ERE"
}

# api_spec_candidate <path> -- true for a JSON or YAML file outside node_modules, vendor and
# .venv: the files whose first 4 KB are worth reading.
api_spec_candidate() {
  case "$1" in *.json|*.yaml|*.yml) ;; *) return 1 ;; esac
  case "/$1" in */node_modules/*|*/vendor/*|*/.venv/*) return 1 ;; esac
}

# api_spec_docs <root> -- every OpenAPI document in the working tree of <root>, tracked or not
# ignored, one path per line relative to <root>, sorted. node_modules, vendor and .venv are
# skipped, as the probe skips them, even when the project does not ignore them.
api_spec_docs() {
  local root="$1" f
  while IFS= read -r -d '' f; do
    api_spec_candidate "$f" || continue
    [ -f "$root/$f" ] || continue
    api_spec_is_doc "$root/$f" && printf '%s\n' "$f"
  done < <({ git -C "$root" ls-files -z --cached 2>/dev/null
             git -C "$root" ls-files -z --others --exclude-standard 2>/dev/null; } | sort -zu)
}

# api_spec_head_docs <root> -- every OpenAPI document in HEAD's tree, the same way.
api_spec_head_docs() {
  local root="$1" f
  while IFS= read -r -d '' f; do
    api_spec_candidate "$f" || continue
    git -C "$root" show "HEAD:$f" 2>/dev/null | head -c 4096 | LC_ALL=C sed $'1s/^\xEF\xBB\xBF//' | grep -qE "$API_SPEC_OAS_ERE" && printf '%s\n' "$f"
  done < <(git -C "$root" ls-tree -r -z --name-only HEAD 2>/dev/null)
}

# api_spec_ruleset <root> -- the first Spectral ruleset at <root>, in Spectral's own order.
api_spec_ruleset() {
  local r
  for r in "${API_SPEC_RULESETS[@]}"; do
    [ -f "$1/$r" ] && { printf '%s\n' "$r"; return 0; }
  done
  return 1
}

# api_spec_mode <dimension> <quality.md or empty> -- the dimension's effective mode, from
# scripts/quality-topology-check.sh --effective; `off` when the topology does not list it.
# Returns 2 when the topology check refuses the file. API_SPEC_ERR holds why.
API_SPEC_ERR=""
api_spec_mode() {
  local eff m
  eff=$(bash "$API_SPEC_LIB_DIR/../quality-topology-check.sh" --effective ${2:+"$2"} 2>&1) \
    || { API_SPEC_ERR=$(printf '%s\n' "$eff" | grep . | tail -n 1); return 2; }
  m=$(printf '%s\n' "$eff" | tr -d '\r' | awk -F'\t' -v id="$1" '$1 == id { print $2 }')
  printf '%s\n' "${m:-off}"
}
API_SPEC_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# api_spec_changed <root> -- every file changed since HEAD in <root>, tracked or untracked,
# NUL-separated, as the phase commit will hold them (the way latency-apdex.sh reads them).
api_spec_changed() {
  { git -C "$1" diff -z --name-only HEAD 2>/dev/null
    git -C "$1" ls-files -z --others --exclude-standard 2>/dev/null; } | sort -zu
}
