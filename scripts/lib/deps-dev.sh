# shellcheck shell=bash
# tech-debt-freshness's checker: how far behind deps.dev's default version a package is
# (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md § The dependency audit, nightly). Sourced by
# scripts/dependency-audit.sh, which runs it over the packages OSV-Scanner lists; never run on
# its own. The registry names this file as the dimension's checker because one checker path
# belongs to one dimension (scripts/quality-registry-check.sh's `shared` check), and the script is
# supply-chain's.
#
# deps.dev API v3 GetPackage (https://docs.deps.dev/api/v3/):
#   GET https://api.deps.dev/v3/systems/{system}/packages/{name}
#   with the name percent-encoded ("replacing special characters (e.g. /) with their
#   percent-encoded forms"), answering versions[], each with versionKey.version and isDefault:
#   "the version that is installed when no version is specified". npm names are used as they
#   are; NuGet names are "normalized by lowercasing". Use of the deps.dev API is subject to the
#   Google API Terms of Service.
#
# Two ecosystems only, npm and NuGet (Marc, 2026-11-06: the stack Sparkle's first real user
# runs). The ecosystem strings are OSV's (https://ossf.github.io/osv-schema/, "npm", "NuGet"),
# since the package list comes from OSV-Scanner's JSON. Any other ecosystem is not counted.
#
#   dd_system <osv ecosystem>   prints npm or nuget; returns 1 for any other ecosystem
#   dd_major <version>          prints the major version of a semver-shaped version: an
#                               optional v, then 2 to 4 dot-separated whole numbers (NuGet
#                               allows a fourth, Revision), then an optional -pre or +build;
#                               returns 1 for anything else
#   dd_default <system> <name>  asks deps.dev; DD_DEFAULT is the default version. Returns 0
#                               found; 1 not counted (DD_WHY: no such package, no default);
#                               2 no reading at all (DD_WHY: unreachable, an HTTP error, a body
#                               that is not its JSON). Needs curl and jq.

DD_BASE="https://api.deps.dev/v3/systems"
DD_SEMVER_RE='^v?([0-9]+)(\.[0-9]+){1,3}([-+][0-9A-Za-z.+-]*)?$'

dd_system() {
  case "$1" in
    npm) printf 'npm' ;;
    NuGet) printf 'nuget' ;;
    *) return 1 ;;
  esac
}

dd_major() {
  [[ "$1" =~ $DD_SEMVER_RE ]] || return 1
  printf '%s' "$((10#${BASH_REMATCH[1]}))"
}

# shellcheck disable=SC2034  # DD_DEFAULT and DD_WHY are read by the script that sources this
dd_default() {
  local sys="$1" name="$2" enc tmp err code rc
  DD_DEFAULT="" DD_WHY=""
  [ "$sys" = nuget ] && name="${name,,}"
  enc=$(jq -rn --arg s "$name" '$s | @uri') || { DD_WHY="jq could not encode '$name'"; return 2; }
  tmp=$(mktemp "${TMPDIR:-/tmp}/depsdev.XXXXXX") || { DD_WHY="cannot make a temp file"; return 2; }
  err=$(mktemp "${TMPDIR:-/tmp}/depsdev-err.XXXXXX") || { rm -f "$tmp"; DD_WHY="cannot make a temp file"; return 2; }
  code=$(curl -sS --max-time 30 -o "$tmp" -w '%{http_code}' "$DD_BASE/$sys/packages/$enc" 2>"$err" < /dev/null); rc=$?
  if [ "$rc" -ne 0 ]; then
    DD_WHY="deps.dev could not be reached: $(tr -d '\r' < "$err" | head -n 1)"
    rm -f "$tmp" "$err"; return 2
  fi
  rm -f "$err"
  case "$code" in
    200) ;;
    404) rm -f "$tmp"; DD_WHY="deps.dev has no $sys package $2"; return 1 ;;
    *) rm -f "$tmp"; DD_WHY="deps.dev answered HTTP $code for $sys $2"; return 2 ;;
  esac
  # shellcheck disable=SC2016  # a jq program, not a shell string
  if ! DD_DEFAULT=$(jq -r 'if (.versions | type) != "array" then error("no versions")
                           else [.versions[] | select(.isDefault == true) | .versionKey.version // empty] | first // "" end' \
                        "$tmp" 2>/dev/null); then
    rm -f "$tmp"; DD_WHY="deps.dev's answer for $sys $2 is not its JSON"; return 2
  fi
  rm -f "$tmp"
  DD_DEFAULT=$(printf '%s' "$DD_DEFAULT" | tr -d '\r')
  [ -n "$DD_DEFAULT" ] || { DD_WHY="deps.dev names no default version for $sys $2"; return 1; }
  return 0
}
