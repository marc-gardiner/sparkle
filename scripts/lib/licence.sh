# shellcheck shell=bash
# Shared by scripts/licence-scan.sh and scripts/quality-topology-check.sh (its `allow-list` check): the two things
# both read about licence-compliance (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md
# § Licence compliance, read from the SBOM). Sourced, never run. Needs bash 4 (${x,,}).
#
#   licence_table_load <licence-sbom-tools.md>
#       LIC_MANIFESTS and LIC_LOCKFILES: the backticked names in the first two columns of the
#       table under `### Pick the Ecosystem and SBOM Tool` in context/licence-sbom-tools.md, the
#       one table that says which manifests an SBOM is built from and with what tool. A change
#       to one of those files is a dependency change. Per row, the ecosystem id is the first
#       backticked word of the Ecosystem column (`node`, `dotnet`): LIC_ECOS lists them in table
#       order, and LIC_ECO_NC holds, at the same index, why that ecosystem cannot be read (the
#       text after `not covered:` in its Tool column, `bun`'s), or nothing. LIC_NAMES,
#       LIC_NAME_ECO and LIC_NAME_KIND (M or L) are every name with its row's id and column
#       (docs/quality-programme-design.md § Every ecosystem in the repo is read). Returns 1, with LIC_ERR, when the file or a
#       `| Manifest | Lockfiles | Ecosystem | Tool |` table is not there, or a row names no
#       ecosystem id, so a reshaped table is an error, never an empty list.
#
#   licence_matches <path> <name>...
#       0 when the file's own name (what follows its last `/`) is one of the names. A name with
#       a `*` in it is a pattern: `*.csproj` names every project file (the .NET row,
#       docs/quality-programme-design.md § .NET in the SBOM table). The other rows' names are literal file names.
#
#   licence_eco_of <path>
#       0 when the file's own name is a name in the table, matched as licence_matches does,
#       with LE set to its row's ecosystem id and LK to M (Manifest) or L (Lockfiles).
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

# shellcheck disable=SC2034  # these are read by the scripts that source this
licence_table_load() {
  local f="$1" kind eco name
  LIC_MANIFESTS=() LIC_LOCKFILES=() LIC_ERR="" LIC_ECOS=() LIC_ECO_NC=()
  LIC_NAMES=() LIC_NAME_ECO=() LIC_NAME_KIND=()
  [ -f "$f" ] || { LIC_ERR="not found: $f"; return 1; }
  while IFS=$'\t' read -r kind eco name; do
    case "$kind" in
      M) LIC_MANIFESTS+=("$name") LIC_NAMES+=("$name") LIC_NAME_ECO+=("$eco") LIC_NAME_KIND+=(M) ;;
      L) LIC_LOCKFILES+=("$name") LIC_NAMES+=("$name") LIC_NAME_ECO+=("$eco") LIC_NAME_KIND+=(L) ;;
      E) LIC_ECOS+=("$eco") LIC_ECO_NC+=("$name") ;;
      X) LIC_ERR="$f: a row of the '| Manifest | Lockfiles |' table names no ecosystem id (a backticked word in its Ecosystem column): $name"; return 1 ;;
    esac
  done < <(awk '
    function emit(k, id, cell,   s) {
      s = cell
      while (match(s, /`[^`]+`/)) { print k "\t" id "\t" substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH) }
    }
    { sub(/\r$/, "") }
    /^#+ / { insec = ($0 ~ /^### Pick the Ecosystem and SBOM Tool[[:space:]]*$/); intab = 0; next }
    !insec { next }
    /^\| *Manifest *\| *Lockfiles *\| *Ecosystem *\| *Tool *\|/ { intab = 1; next }
    intab && /^\|[-:| ]+\|[[:space:]]*$/ { next }
    intab && !/^\|/ { intab = 0; next }
    intab {
      split($0, c, "|")
      id = ""; if (match(c[4], /`[^`]+`/)) id = substr(c[4], RSTART + 1, RLENGTH - 2)
      if (id == "") { print "X\t-\t" $0; next }
      why = ""
      if (match(c[5], /not covered: /)) { why = substr(c[5], RSTART + RLENGTH); gsub(/[`*]/, "", why); sub(/[[:space:]]+$/, "", why) }
      print "E\t" id "\t" why
      emit("M", id, c[2]); emit("L", id, c[3])
    }
  ' "$f")
  [ "${#LIC_MANIFESTS[@]}" -gt 0 ] && return 0
  LIC_ERR="no manifest read from $f: expected a '| Manifest | Lockfiles | Ecosystem | Tool |' table under '### Pick the Ecosystem and SBOM Tool'"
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

# shellcheck disable=SC2034  # LE and LK are read by the scripts that source this
licence_eco_of() {
  local base="${1##*/}" i
  for i in "${!LIC_NAMES[@]}"; do
    # shellcheck disable=SC2053  # unquoted on purpose, as in licence_matches
    if [[ "$base" == ${LIC_NAMES[i]} ]]; then LE="${LIC_NAME_ECO[i]}" LK="${LIC_NAME_KIND[i]}"; return 0; fi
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
