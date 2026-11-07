#!/usr/bin/env bash
# licence-compliance's reading: how many of the project's dependencies carry a licence its
# allow-list does not allow (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md § 31).
#
# The allow-list is licence-compliance's `standard:` in .sparkle/quality.md, read through
# scripts/quality-topology-check.sh --standard, which checks it first (QT9):
#
#   standard: "allow-list: MIT, Apache-2.0, BSD-3-Clause; except left-pad@1.3.0 — vendored, MIT text in repo"
#
# The licences come from a CycloneDX JSON SBOM at <repo>/.sparkle/.local/licence/sbom.cdx.json,
# which build-verifier-agent writes at Step 7 with the tool context/ignite/sbom-init.md's table
# names for the project's manifest. Every entry of `components`, nested ones included, is a
# dependency; metadata.component, the project itself, is not. A component's `licenses` is
# either one SPDX expression or a list of licences (https://cyclonedx.org/docs/1.6/json/,
# components[].licenses). The rules (SPDX 2.3.1 Annex D,
# https://spdx.github.io/spdx-spec/v2.3.1/SPDX-license-expressions/):
#   - An id matches an allow-list id case-insensitively (D.2); `+` is part of the id.
#   - `A OR B` is allowed when either side is; `A AND B` only when both are. AND binds tighter
#     than OR, parentheses group, and the operators are upper case (D.2, D.4.5).
#   - `A WITH E` is allowed when the allow-list holds `A WITH E` or `A`.
#   - Several entries in one component's list must all be allowed.
#   - A licence given only by name is allowed when the name is itself an allowed id.
#   - No licence data, or an expression that does not parse, is a violation (fail closed).
#   - An `except <package> — <reason>` clears a violation for <package>: its name, group/name,
#     name@version or group/name@version.
#
# It runs only when the phase changed a dependency file: a manifest or lockfile named in the
# first two columns of sbom-init.md's table, anywhere in the repo, changed since HEAD (tracked or
# untracked, as scripts/quality-evidence.sh's phase files are). A name there with a `*` is a
# pattern over the file's own name (`*.csproj`, docs/quality-programme-design.md § 41).
#
# Usage:
#   licence-scan.sh [--quality <quality.md>] <repo>
#       The reading. The last line is one of:
#         licence: <N> violation(s) among <M> component(s)   exit 0 when N is 0, else 1
#         licence: skipped — no dependency change            exit 0
#         licence: not covered — <why>                       exit 2 (no SBOM, a stale one, no jq,
#                                                            no usable allow-list, no components)
#       above it one `violation: <component> — <why>` or `excepted: <component> — <reason>`
#       line per component that is not simply allowed.
#   licence-scan.sh --needs-sbom [--quality <quality.md>] <repo>
#       For the verifier: `sbom: needed — <files> changed; write a CycloneDX JSON SBOM to <path>`,
#       or `sbom: not needed — <why>` (licence-compliance is off or n/a, or no dependency
#       file changed). Exit 0 either way.
#   --quality is the project's quality.md, as scripts/quality-evidence.sh takes it (left out:
#   the topology check's own default, .sparkle/quality.md in the current directory).
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 2 on a usage error too, with no `licence:` line.

set -uo pipefail

die() { printf 'licence-scan: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOPO="$SCRIPT_DIR/quality-topology-check.sh"
TABLE="$SCRIPT_DIR/../context/ignite/sbom-init.md"
SBOM_REL=.sparkle/.local/licence/sbom.cdx.json
# shellcheck source=lib/licence.sh
. "$SCRIPT_DIR/lib/licence.sh"

USAGE="usage: licence-scan.sh [--needs-sbom] [--quality <quality.md>] <repo>"
ACTION=scan QUALITY="" ROOT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --quality) [ $# -ge 2 ] && [ -n "$2" ] || die "--quality takes a file"; QUALITY="$2"; shift 2 ;;
    --needs-sbom) ACTION=needs; shift ;;
    -*) die "unknown flag '$1' — the flags are --quality and --needs-sbom; there is no override" ;;
    *) [ -z "$ROOT" ] || die "one repo only — $USAGE"; ROOT="$1"; shift ;;
  esac
done
[ -n "$ROOT" ] || die "$USAGE"
[ -d "$ROOT" ] || die "not a directory: $ROOT"
[ -z "$QUALITY" ] || [ -f "$QUALITY" ] || die "quality.md not found: $QUALITY"
ROOT=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || die "not a git repository: $ROOT"
licence_table_load "$TABLE" || die "$LIC_ERR"

# --- the dependency files changed since HEAD -------------------------------------------
DEP=()
while IFS= read -r -d '' f; do
  [ -n "$f" ] && licence_matches "$f" "${LIC_MANIFESTS[@]}" ${LIC_LOCKFILES[@]+"${LIC_LOCKFILES[@]}"} && DEP+=("$f")
done < <({ git -C "$ROOT" diff -z --name-only HEAD 2>/dev/null
           git -C "$ROOT" ls-files -z --others --exclude-standard 2>/dev/null; } | sort -zu)

joined() { local IFS=,; printf '%s' "$*" | sed 's/,/, /g'; }

if [ "$ACTION" = needs ]; then
  eff=$(bash "$TOPO" --effective ${QUALITY:+"$QUALITY"} 2>&1 < /dev/null); rc=$?
  [ "$rc" -eq 0 ] || die "the project's quality.md fails scripts/quality-topology-check.sh (exit $rc) — run it for the reasons"
  mode=$(printf '%s\n' "$eff" | tr -d '\r' | awk -F'\t' '$1 == "licence-compliance" { print $2 }')
  case "$mode" in
    enforce|advise) ;;
    *) printf 'sbom: not needed — licence-compliance is %s\n' "${mode:-not in the registry}"; exit 0 ;;
  esac
  if [ "${#DEP[@]}" -eq 0 ]; then printf 'sbom: not needed — no dependency change\n'; exit 0; fi
  printf 'sbom: needed — %s changed; write a CycloneDX JSON SBOM to %s\n' "$(joined "${DEP[@]}")" "$ROOT/$SBOM_REL"
  exit 0
fi

# --- the reading -----------------------------------------------------------------------
nc() { printf 'licence: not covered — %s\n' "$1"; exit 2; }

if [ "${#DEP[@]}" -eq 0 ]; then printf 'licence: skipped — no dependency change\n'; exit 0; fi

std=$(bash "$TOPO" --standard licence-compliance ${QUALITY:+"$QUALITY"} 2>/dev/null < /dev/null) \
  || nc "the project's quality.md fails scripts/quality-topology-check.sh, so no allow-list was read"
std=$(printf '%s' "$std" | tr -d '\r')
licence_allow_parse "$std" || nc "licence-compliance's standard is not a usable allow-list: ${LA_ERRS[0]}"

command -v jq >/dev/null 2>&1 || nc "jq not found, so the SBOM could not be read"
SBOM="$ROOT/$SBOM_REL"
[ -f "$SBOM" ] || nc "no SBOM at $SBOM_REL: build-verifier-agent writes it at Step 7 when a dependency file changes, with the tool context/ignite/sbom-init.md names"
for f in "${DEP[@]}"; do
  if [ -f "$ROOT/$f" ] && [ "$ROOT/$f" -nt "$SBOM" ]; then
    nc "the SBOM at $SBOM_REL is older than $f: it was not built after the change"
  fi
done

# One record per component, fields split by \x1e: group, name, version, and its licence
# entries split by \x1f, each I:<id>, E:<expression>, N:<name> or ? (none of the three).
# shellcheck disable=SC2016  # a jq program, not a shell string
JQ='
  if type != "object" or .bomFormat != "CycloneDX" then error("bomFormat is not CycloneDX") else . end
  | [.components[]? | recurse(.components[]?)] | .[]
  | [ (.group // "" | tostring), (.name // "" | tostring), (.version // "" | tostring),
      ([.licenses[]? | if (.expression // "") != "" then "E:" + .expression
                       elif (.license.id // "") != "" then "I:" + .license.id
                       elif (.license.name // "") != "" then "N:" + .license.name
                       else "?" end] | join("\u001f")) ]
  | join("\u001e")'
rows=$(jq -r "$JQ" "$SBOM" 2>&1) || nc "$SBOM_REL is not a CycloneDX JSON SBOM ($(printf '%s\n' "$rows" | tr -d '\r' | head -n 1))"
rows=$(printf '%s\n' "$rows" | tr -d '\r')

# --- the rules -------------------------------------------------------------------------
# id_allowed <id or "id WITH exc"> -- 0 when the allow-list holds it, case-insensitively.
id_allowed() {
  local want="${1,,}" a
  for a in "${LA_IDS[@]}"; do [ "${a,,}" = "$want" ] && return 0; done
  return 1
}

# A recursive-descent reader over TOK from P; each sets V to 1 (allowed) or 0, and returns 1
# when the expression does not parse.
TOK=() P=0 V=0
is_op() { case "$1" in AND|OR|WITH|"("|")"|"") return 0 ;; esac; return 1; }
parse_or() {
  local acc
  parse_and || return 1; acc=$V
  while [ "${TOK[P]:-}" = OR ]; do
    P=$((P + 1)); parse_and || return 1
    [ "$V" = 1 ] && acc=1
  done
  V=$acc
}
parse_and() {
  local acc
  parse_term || return 1; acc=$V
  while [ "${TOK[P]:-}" = AND ]; do
    P=$((P + 1)); parse_term || return 1
    [ "$V" = 1 ] || acc=0
  done
  V=$acc
}
parse_term() {
  local t="${TOK[P]:-}" exc
  if [ "$t" = "(" ]; then
    P=$((P + 1)); parse_or || return 1
    [ "${TOK[P]:-}" = ")" ] || return 1
    P=$((P + 1)); return 0
  fi
  is_op "$t" && return 1
  [[ "$t" =~ $LIC_ID_RE ]] || return 1
  P=$((P + 1))
  if [ "${TOK[P]:-}" = WITH ]; then
    exc="${TOK[P+1]:-}"
    is_op "$exc" && return 1
    [[ "$exc" =~ $LIC_EXC_RE ]] || return 1
    P=$((P + 2))
    if id_allowed "$t WITH $exc" || id_allowed "$t"; then V=1; else V=0; fi
    return 0
  fi
  if id_allowed "$t"; then V=1; else V=0; fi
}
# expr_ok <expression> -- 0 allowed, 1 not allowed, 2 does not parse.
expr_ok() {
  local s="$1"
  s="${s//(/ ( }"; s="${s//)/ ) }"
  read -ra TOK <<< "$s"
  P=0 V=0
  [ "${#TOK[@]}" -gt 0 ] || return 2
  parse_or || return 2
  [ "$P" -eq "${#TOK[@]}" ] || return 2
  [ "$V" = 1 ] && return 0
  return 1
}

# lic_ok <entries> -- 0 when every entry is allowed; WHY says why not.
WHY=""
lic_ok() {
  local e rc
  local -a entries=()
  [ -z "$1" ] || IFS=$'\x1f' read -ra entries <<< "$1"
  if [ "${#entries[@]}" -eq 0 ]; then WHY="no licence data"; return 1; fi
  for e in "${entries[@]}"; do
    case "$e" in
      I:*|E:*)
        expr_ok "${e#?:}"; rc=$?
        case "$rc" in
          1) WHY="${e#?:} is not on the allow-list"; return 1 ;;
          2) WHY="'${e#?:}' is not a valid SPDX expression"; return 1 ;;
        esac ;;
      N:*) id_allowed "${e#N:}" || { WHY="licence named '${e#N:}', not an SPDX id on the allow-list"; return 1; } ;;
      *) WHY="no licence data"; return 1 ;;
    esac
  done
  return 0
}

# excepted <group> <name> <version> -- 0 when an exception names the component; EWHY is its reason.
EWHY=""
excepted() {
  local i c
  local -a cands=("$2" "$2@$3")
  [ -z "$1" ] || cands+=("$1/$2" "$1/$2@$3")
  for i in "${!LA_EXC[@]}"; do
    for c in "${cands[@]}"; do
      [ "${LA_EXC[i]}" = "$c" ] && { EWHY="${LA_WHY[i]}"; return 0; }
    done
  done
  return 1
}

TOTAL=0 VIOL=0
while IFS=$'\x1e' read -r grp name ver lics; do
  [ -n "$grp$name$ver$lics" ] || continue
  TOTAL=$((TOTAL + 1))
  who="${grp:+$grp/}${name:-(no name)}${ver:+@$ver}"
  lic_ok "$lics" && continue
  if excepted "$grp" "$name" "$ver"; then printf 'excepted: %s — %s\n' "$who" "$EWHY"; continue; fi
  VIOL=$((VIOL + 1))
  printf 'violation: %s — %s\n' "$who" "$WHY"
done <<< "$rows"

[ "$TOTAL" -gt 0 ] || nc "$SBOM_REL lists no components, so there was nothing to read"
printf 'licence: %s violation(s) among %s component(s)\n' "$VIOL" "$TOTAL"
[ "$VIOL" -eq 0 ]
