# shellcheck shell=bash
# Shared by scripts/licence-scan.sh and scripts/quality-topology-check.sh (QT9): the two things
# both read about licence-compliance (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md
# § 31). Sourced, never run. Needs bash 4 (${x,,}).
#
#   licence_table_load <sbom-init.md>
#       LIC_MANIFESTS and LIC_LOCKFILES: the backticked names in the first two columns of the
#       table under `### Pick the Ecosystem and SBOM Tool` in context/ignite/sbom-init.md, the
#       one table that says which manifests an SBOM is built from and with what tool. A change
#       to one of those files is a dependency change. Returns 1, with LIC_ERR, when the file or
#       a `| Manifest | Lockfiles |` table is not there, so a reshaped table is an error, never
#       an empty list.
#
#   licence_matches <path> <name>...
#       0 when the file's own name (what follows its last `/`) is one of the names. A name with
#       a `*` in it is a pattern: `*.csproj` names every project file (the .NET row,
#       docs/quality-programme-design.md § 40). The other rows' names are literal file names.
#
#   licence_allow_parse <standard>
#       licence-compliance's standard: field in .sparkle/quality.md:
#         allow-list: <id>[, <id>...][; except <package> — <reason>]...
#       LA_IDS is each allowed licence (an SPDX id, a LicenseRef-, or `<id> WITH <exception>`),
#       LA_EXC and LA_WHY each exception's package and reason, LA_ERRS what is wrong with it.
#       Returns 0 when LA_ERRS is empty. An allow-list naming no licence is an error: that is
#       the shape /sparkle:ignite proposes, for the human to fill in.

# An SPDX short id, or a LicenseRef (with its optional DocumentRef), with an optional `+`:
# idstring is letters, digits, `-` and `.` (SPDX 2.3.1 Annex D.1).
LIC_ID_RE='^(DocumentRef-[A-Za-z0-9.-]+:)?[A-Za-z0-9.-]+\+?$'
LIC_EXC_RE='^[A-Za-z0-9.-]+$'

lic_trim() { local x="$1"; x="${x#"${x%%[![:space:]]*}"}"; x="${x%"${x##*[![:space:]]}"}"; printf '%s' "$x"; }

# shellcheck disable=SC2034  # LIC_MANIFESTS, LIC_LOCKFILES and LIC_ERR are read by the scripts that source this
licence_table_load() {
  local f="$1" kind name
  LIC_MANIFESTS=() LIC_LOCKFILES=() LIC_ERR=""
  [ -f "$f" ] || { LIC_ERR="not found: $f"; return 1; }
  while IFS=$'\t' read -r kind name; do
    case "$kind" in
      M) LIC_MANIFESTS+=("$name") ;;
      L) LIC_LOCKFILES+=("$name") ;;
    esac
  done < <(awk '
    function emit(k, cell,   s) {
      s = cell
      while (match(s, /`[^`]+`/)) { print k "\t" substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH) }
    }
    { sub(/\r$/, "") }
    /^#+ / { insec = ($0 ~ /^### Pick the Ecosystem and SBOM Tool[[:space:]]*$/); intab = 0; next }
    !insec { next }
    /^\| *Manifest *\| *Lockfiles *\|/ { intab = 1; next }
    intab && /^\|[-:| ]+\|[[:space:]]*$/ { next }
    intab && !/^\|/ { intab = 0; next }
    intab { split($0, c, "|"); emit("M", c[2]); emit("L", c[3]) }
  ' "$f")
  [ "${#LIC_MANIFESTS[@]}" -gt 0 ] && return 0
  LIC_ERR="no manifest read from $f: expected a '| Manifest | Lockfiles |' table under '### Pick the Ecosystem and SBOM Tool'"
  return 1
}

licence_matches() {
  local base="${1##*/}" n
  shift
  for n in "$@"; do
    # shellcheck disable=SC2053  # unquoted on purpose: a name with a * is a pattern
    [[ "$base" == $n ]] && return 0
  done
  return 1
}

# shellcheck disable=SC2034  # LA_EXC and LA_WHY are read by the scripts that source this
licence_allow_parse() {
  local s="$1" id clause pkg why base exc
  local -a parts=() ids=()
  local exc_re='^except ([^[:space:]]+) — (.*[^[:space:]])$'
  LA_IDS=() LA_EXC=() LA_WHY=() LA_ERRS=()
  if [[ "$s" != allow-list:* ]]; then
    LA_ERRS+=("standard '$s' is not an allow-list — write it as \"allow-list: MIT, Apache-2.0\"")
    return 1
  fi
  s="${s#allow-list:}"
  IFS=';' read -ra parts <<< "$s"
  IFS=',' read -ra ids <<< "${parts[0]:-}"
  for id in ${ids[@]+"${ids[@]}"}; do
    id=$(lic_trim "$id")
    [ -n "$id" ] || continue
    base="$id" exc=""
    if [[ "$id" == *" WITH "* ]]; then base="${id%% WITH *}"; exc="${id#* WITH }"; fi
    if ! [[ "$base" =~ $LIC_ID_RE ]] || { [ -n "$exc" ] && ! [[ "$exc" =~ $LIC_EXC_RE ]]; }; then
      LA_ERRS+=("'$id' is not an SPDX licence id (letters, digits, '-' and '.', an optional '+', an optional ' WITH <exception>')")
      continue
    fi
    case "${base,,}" in
      noassertion|none)
        LA_ERRS+=("'$id' is not a licence: an unknown licence is a violation, so allow it per package with '; except <package> — <reason>'")
        continue ;;
    esac
    LA_IDS+=("$id")
  done
  if [ "${#LA_IDS[@]}" -eq 0 ] && [ "${#LA_ERRS[@]}" -eq 0 ]; then
    LA_ERRS+=("the allow-list names no licence — list the SPDX ids the project accepts, e.g. \"allow-list: MIT, Apache-2.0\"")
  fi
  for clause in "${parts[@]:1}"; do
    clause=$(lic_trim "$clause")
    [ -n "$clause" ] || continue
    if [[ "$clause" =~ $exc_re ]]; then
      pkg="${BASH_REMATCH[1]}" why="${BASH_REMATCH[2]}"
      LA_EXC+=("$pkg") LA_WHY+=("$why")
    else
      LA_ERRS+=("'$clause' — an exception is written 'except <package> — <reason>', and the reason is required")
    fi
  done
  [ "${#LA_ERRS[@]}" -eq 0 ]
}
