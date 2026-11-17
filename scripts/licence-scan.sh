#!/usr/bin/env bash
# licence-compliance's reading: how many of the project's dependencies carry a licence its
# allow-list does not allow (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md § Licence compliance, read from the SBOM,
# and docs/quality-programme-design.md § Every ecosystem in the repo is read for several ecosystems in one repo).
#
# The allow-list is licence-compliance's `standard:` in .sparkle/quality.md, read through
# scripts/quality-topology-check.sh --standard, which checks it first (the `allow-list` check):
#
#   standard: "allow-list: MIT, Apache-2.0, BSD-3-Clause; except left-pad@1.3.0 — vendored, MIT text in repo"
#
# The licences come from CycloneDX JSON SBOMs under <repo>/.sparkle/.local/licence/, which
# build-verifier-agent writes in build's verifier with the tool context/licence-sbom-tools.md's table names
# for each ecosystem. An ecosystem is a row of that table, named by the id in its Ecosystem
# column; it is in the repo when any file its first two columns name is on disk, tracked or
# untracked and not ignored. Each folder that holds a manifest of it gets its own SBOM, built in
# that folder: <id>.cdx.json for the repo root, <id>/<folder>.cdx.json for any other folder
# (node/e2e.cdx.json for e2e/package.json). .NET's tool reads one file
# (https://github.com/CycloneDX/cyclonedx-dotnet), so .NET has one SBOM per project file and per
# packages.config, at dotnet/<that file's path>.cdx.json. `--sources` lists them. A manifest in an
# ignored folder, or one deleted, builds no SBOM, and an SBOM left over from it is not read.
#
# Every entry of an SBOM's `components`, nested ones included, is a dependency;
# metadata.component, the project itself, is not. The same component in two SBOMs of one
# ecosystem is counted once (an npm workspace root's SBOM may list its members' packages too). A component's `licenses` is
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
# first two columns of licence-sbom-tools.md's table, anywhere in the repo, changed since HEAD (tracked or
# untracked, as scripts/quality-evidence.sh's phase files are). A name there with a `*` is a
# pattern over the file's own name (`*.csproj`, docs/quality-programme-design.md § .NET in the SBOM table).
#
# Bun (docs/quality-programme-design.md § Bun is read): a bun.lock is the manifest of the `bun` row, built with cdxgen, which reads the lockfile
# itself (no install, no node_modules). A folder at or below a bun.lock is read from it, so the
# Node row builds no SBOM of its own there: `npm sbom` reads node_modules, and fails without them.
# Bun's binary lockfile, bun.lockb, has no tool (cdxgen does not parse it).
#
# Fail closed (docs/quality-programme-design.md § Every ecosystem in the repo is read): an ecosystem the scan could not read is never a pass for the repo. That is
# an ecosystem with no SBOM tool (Bun's bun.lockb), lockfiles and no manifest, or for any one folder a
# missing SBOM, one older than a changed dependency file (of any ecosystem: every SBOM is rebuilt
# at each dependency change), or one that is not CycloneDX; or SBOMs that list no component. Any
# of these makes the whole reading `not covered`, naming each ecosystem and folder and what was
# read.
#
# Usage:
#   licence-scan.sh [--quality <quality.md>] <repo>
#       The reading. The last line is one of:
#         licence: <N> violation(s) among <M> component(s) — read: <ecosystems>
#                                                            exit 0 when N is 0, else 1
#         licence: skipped — no dependency change            exit 0
#         licence: not covered — <why>                       exit 2 (an ecosystem not read, no jq,
#                                                            no usable allow-list, no components)
#       where <ecosystems> (a full read, docs/quality-programme-design.md § A full licence read names its ecosystems) is every ecosystem read, each its table id, in
#       the order of context/licence-sbom-tools.md's table, `, ` between them; and
#       <why>, when ecosystems were not read, is `<ecosystem>: <why>` for each, `; `
#       between them, then `; read <ecosystem>: <N> violation(s) among <M> component(s)` for
#       each one read. Above it, one `violation: <component> — <why>` or
#       `excepted: <component> — <reason>` line per component that is not simply allowed, and
#       one `read: <ecosystem> — <N> violation(s) among <M> component(s), from <K> SBOM(s)` line
#       per ecosystem read.
#   licence-scan.sh --needs-sbom [--quality <quality.md>] <repo>
#       For the verifier: `sbom: not needed — <why>` (licence-compliance is off or n/a, or no
#       dependency file changed), or `sbom: needed — <files> changed; ...` followed by the
#       --sources lines, each `build:` line's name made a path under <repo>/.sparkle/.local/licence/.
#       Exit 0 either way.
#   licence-scan.sh --sources <repo>
#       One `build: <ecosystem> <folder or file> — <name>` line per SBOM the repo needs (the
#       folder to run the tool in, `.` for the repo root, or for .NET the file to give it), and one
#       `cannot build: <ecosystem>: <why>` line per ecosystem no SBOM can be built for. Read by
#       build-verifier-agent (context/licence-sbom-tools.md). Exit 0.
#   --quality is the project's quality.md, as scripts/quality-evidence.sh takes it (left out:
#   the topology check's own default, .sparkle/quality.md in the current directory).
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 2 on a usage error too, with no `licence:` line.

set -uo pipefail

die() { printf 'licence-scan: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOPO="$SCRIPT_DIR/quality-topology-check.sh"
TABLE="$SCRIPT_DIR/../context/licence-sbom-tools.md"
SBOM_DIR=.sparkle/.local/licence
# shellcheck source=lib/licence.sh
. "$SCRIPT_DIR/lib/licence.sh"

USAGE="usage: licence-scan.sh [--needs-sbom | --sources] [--quality <quality.md>] <repo>"
ACTION=scan QUALITY="" ROOT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --quality) [ $# -ge 2 ] && [ -n "$2" ] || die "--quality takes a file"; QUALITY="$2"; shift 2 ;;
    --needs-sbom) ACTION=needs; shift ;;
    --sources) ACTION=sources; shift ;;
    -*) die "unknown flag '$1' — the flags are --quality, --needs-sbom and --sources; there is no override" ;;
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

# --- the SBOMs the repo needs, one per folder of an ecosystem (docs/quality-programme-design.md § Every ecosystem in the repo is read) ---------------------
# bun_covers <folder> -- 0 when the folder, or one above it, holds a bun.lock in the repo (tracked,
# or untracked and not ignored: the same list plan_sources reads).
bun_covers() {
  local p="$1" f
  while :; do
    for f in ${BUN_LOCKS[@]+"${BUN_LOCKS[@]}"}; do [ "$f" = "$p" ] && return 0; done
    [ "$p" = . ] && return 1
    case "$p" in */*) p="${p%/*}" ;; *) p=. ;; esac
  done
}
# plan_sources -- SRC_ECO, SRC_FROM (the folder the tool runs in, or .NET's file), SRC_NAME (the
# SBOM's name under SBOM_DIR) and SRC_LABEL per SBOM; GAPS, each ecosystem no SBOM can be built for.
# A lockfile adds no folder: one in a folder with no manifest of its ecosystem builds nothing (it
# is still a dependency change), and an ecosystem with lockfiles only is a GAP.
plan_sources() {
  local f i j eco nc d n seen covered
  local -a files=() fecos=() fkinds=() mine=() dirs=() kept=()
  while IFS= read -r -d '' f; do
    [ -n "$f" ] && [ -f "$ROOT/$f" ] && licence_eco_of "$f" || continue
    files+=("$f") fecos+=("$LE") fkinds+=("$LK")
  done < <(git -C "$ROOT" ls-files -z --cached --others --exclude-standard 2>/dev/null | LC_ALL=C sort -zu)
  SRC_ECO=() SRC_FROM=() SRC_NAME=() SRC_LABEL=() GAPS=() BUN_LOCKS=()
  for i in "${!files[@]}"; do
    [ "${files[i]##*/}" = bun.lock ] || continue
    d="${files[i]%/*}"; [ "$d" != "${files[i]}" ] || d=.
    BUN_LOCKS+=("$d")
  done
  for i in "${!LIC_ECOS[@]}"; do
    eco="${LIC_ECOS[i]}" nc="${LIC_ECO_NC[i]}" mine=() dirs=()
    for j in "${!files[@]}"; do
      [ "${fecos[j]}" = "$eco" ] || continue
      mine+=("${files[j]}")
      [ "${fkinds[j]}" = M ] || continue
      d="${files[j]%/*}"; [ "$d" != "${files[j]}" ] || d=.
      seen=0; for f in ${dirs[@]+"${dirs[@]}"}; do [ "$f" = "$d" ] && seen=1; done
      [ "$seen" = 1 ] && continue
      # The repo root first, then the other folders in path order.
      if [ "$d" = . ]; then dirs=(. ${dirs[@]+"${dirs[@]}"}); else dirs+=("$d"); fi
    done
    [ "${#mine[@]}" -gt 0 ] || continue
    covered=0
    if [ "$eco" = node ]; then
      # A folder at or below a bun.lock is built with cdxgen from it (docs/quality-programme-design.md § Bun is read), not with npm sbom.
      kept=()
      for d in ${dirs[@]+"${dirs[@]}"}; do
        if bun_covers "$d"; then covered=1; else kept+=("$d"); fi
      done
      dirs=()
      for d in ${kept[@]+"${kept[@]}"}; do dirs+=("$d"); done
    fi
    if [ -n "$nc" ]; then GAPS+=("$eco: $nc ($(joined "${mine[@]}"))"); continue; fi
    if [ "$eco" = dotnet ]; then
      n=0
      for f in "${mine[@]}"; do
        case "${f##*/}" in *.csproj|*.fsproj|*.vbproj|packages.config) ;; *) continue ;; esac
        SRC_ECO+=("$eco") SRC_FROM+=("$f") SRC_NAME+=("dotnet/$f.cdx.json") SRC_LABEL+=("dotnet $f")
        n=$((n + 1))
      done
      [ "$n" -gt 0 ] || GAPS+=("dotnet: no project file or packages.config to build an SBOM from")
      continue
    fi
    [ "${#dirs[@]}" -gt 0 ] || [ "$covered" = 1 ] || { GAPS+=("$eco: no manifest to build an SBOM from, only $(joined "${mine[@]}")"); continue; }
    # One SBOM per folder that holds a manifest: the repo root's is <eco>.cdx.json, any other
    # folder's mirrors its path under <eco>/, so no two folders share a file.
    for d in "${dirs[@]}"; do
      SRC_ECO+=("$eco") SRC_FROM+=("$d")
      if [ "$d" = . ]; then SRC_NAME+=("$eco.cdx.json") SRC_LABEL+=("$eco")
      else SRC_NAME+=("$eco/$d.cdx.json") SRC_LABEL+=("$eco $d"); fi
    done
  done
}

if [ "$ACTION" = sources ]; then
  plan_sources
  for i in "${!SRC_ECO[@]}"; do printf 'build: %s %s — %s\n' "${SRC_ECO[i]}" "${SRC_FROM[i]}" "${SRC_NAME[i]}"; done
  for g in ${GAPS[@]+"${GAPS[@]}"}; do printf 'cannot build: %s\n' "$g"; done
  exit 0
fi

if [ "$ACTION" = needs ]; then
  eff=$(bash "$TOPO" --effective ${QUALITY:+"$QUALITY"} 2>&1 < /dev/null); rc=$?
  [ "$rc" -eq 0 ] || die "the project's quality.md fails scripts/quality-topology-check.sh (exit $rc) — run it for the reasons"
  mode=$(printf '%s\n' "$eff" | tr -d '\r' | awk -F'\t' '$1 == "licence-compliance" { print $2 }')
  case "$mode" in
    enforce|advise) ;;
    *) printf 'sbom: not needed — licence-compliance is %s\n' "${mode:-not in the registry}"; exit 0 ;;
  esac
  if [ "${#DEP[@]}" -eq 0 ]; then printf 'sbom: not needed — no dependency change\n'; exit 0; fi
  plan_sources
  printf 'sbom: needed — %s changed; build every SBOM below, each a CycloneDX JSON SBOM at the path its build: line names\n' "$(joined "${DEP[@]}")"
  for i in "${!SRC_ECO[@]}"; do printf 'build: %s %s — %s\n' "${SRC_ECO[i]}" "${SRC_FROM[i]}" "$ROOT/$SBOM_DIR/${SRC_NAME[i]}"; done
  for g in ${GAPS[@]+"${GAPS[@]}"}; do printf 'cannot build: %s\n' "$g"; done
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

# Each SBOM, read only when it is there, built after every changed dependency file, and
# CycloneDX. ALL is every record, each led by its ecosystem; READ, the ecosystems read.
plan_sources
ALL="" READ=() NSB=()
for i in "${!SRC_ECO[@]}"; do
  sb="$ROOT/$SBOM_DIR/${SRC_NAME[i]}" rel="$SBOM_DIR/${SRC_NAME[i]}"
  [ -f "$sb" ] || { GAPS+=("${SRC_LABEL[i]}: no SBOM at $rel"); continue; }
  stale=""
  for f in "${DEP[@]}"; do
    if [ -f "$ROOT/$f" ] && [ "$ROOT/$f" -nt "$sb" ]; then stale="$f"; break; fi
  done
  if [ -n "$stale" ]; then GAPS+=("${SRC_LABEL[i]}: the SBOM at $rel is older than $stale, so it was not built after the change"); continue; fi
  if ! rows=$(jq -r "$JQ" "$sb" 2>&1); then
    GAPS+=("${SRC_LABEL[i]}: $rel is not a CycloneDX JSON SBOM ($(printf '%s\n' "$rows" | tr -d '\r' | head -n 1))")
    continue
  fi
  ALL+=$(printf '%s\n' "$rows" | tr -d '\r' | awk -v e="${SRC_ECO[i]}" 'NF { print e "\036" $0 }')$'\n'
  j=-1; for k in "${!READ[@]}"; do [ "${READ[k]}" = "${SRC_ECO[i]}" ] && j=$k; done
  if [ "$j" -lt 0 ]; then READ+=("${SRC_ECO[i]}") NSB+=(1); else NSB[j]=$((NSB[j] + 1)); fi
done
rows=$(printf '%s' "$ALL" | LC_ALL=C sort -u)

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
declare -A ETOT=() EVIOL=()
for e in ${READ[@]+"${READ[@]}"}; do ETOT[$e]=0 EVIOL[$e]=0; done
while IFS=$'\x1e' read -r eco grp name ver lics; do
  [ -n "$grp$name$ver$lics" ] || continue
  TOTAL=$((TOTAL + 1)) ETOT[$eco]=$((ETOT[$eco] + 1))
  who="${grp:+$grp/}${name:-(no name)}${ver:+@$ver}"
  lic_ok "$lics" && continue
  if excepted "$grp" "$name" "$ver"; then printf 'excepted: %s — %s\n' "$who" "$EWHY"; continue; fi
  VIOL=$((VIOL + 1)) EVIOL[$eco]=$((EVIOL[$eco] + 1))
  printf 'violation: %s — %s\n' "$who" "$WHY"
done <<< "$rows"

# --- the verdict: a partial read is never a pass (docs/quality-programme-design.md § Every ecosystem in the repo is read) --------------------------------
SUMMARY="" RLIST=""
for k in "${!READ[@]}"; do
  e="${READ[k]}"
  if [ "${ETOT[$e]}" -eq 0 ]; then GAPS+=("$e: no component in its SBOM(s), so nothing was read"); continue; fi
  printf 'read: %s — %s violation(s) among %s component(s), from %s SBOM(s)\n' "$e" "${EVIOL[$e]}" "${ETOT[$e]}" "${NSB[k]}"
  SUMMARY+="; read $e: ${EVIOL[$e]} violation(s) among ${ETOT[$e]} component(s)"
  RLIST+="${RLIST:+, }$e"
done
if [ "${#GAPS[@]}" -gt 0 ]; then
  why="${GAPS[0]}"
  for g in "${GAPS[@]:1}"; do why+="; $g"; done
  nc "$why$SUMMARY"
fi
[ "$TOTAL" -gt 0 ] || nc "no dependency file of any ecosystem is left in the repo, so there was nothing to read"
# A full read names every ecosystem it read (docs/quality-programme-design.md § A full licence read names its ecosystems), in READ's order: plan_sources walks the
# table's rows in order, so the list is the table's order, whatever order the SBOMs were written.
printf 'licence: %s violation(s) among %s component(s) — read: %s\n' "$VIOL" "$TOTAL" "$RLIST"
[ "$VIOL" -eq 0 ]
