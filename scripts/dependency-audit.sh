#!/usr/bin/env bash
# The dependency audit: two readings from one OSV-Scanner run over the project's lockfiles
# (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md § The dependency audit, nightly). Both dimensions are
# `nightly` in context/quality-registry.yaml, so nothing runs this per phase: the nightly workflow
# scripts/quality-ci.sh generates runs it, and scripts/readings-record.sh stores its lines on the
# sparkle-readings branch (docs/quality-programme-design.md § Scheduled readings get a home). It prints; it writes nothing.
#
#   supply-chain         the vulnerability groups at or above the min-severity its standard
#                        names (min-severity=high by default, CVSS 7.0), among every package
#                        OSV-Scanner found
#   tech-debt-freshness  two halves, one line (docs/quality-programme-design.md § The tech-debt trend, nightly): the npm
#                        and NuGet packages whose major version is below that of deps.dev's
#                        default version (scripts/lib/deps-dev.sh), and whether the debt count
#                        (TODO/FIXME/HACK/XXX markers plus source files over the line limit,
#                        scripts/structure-scan.sh's TODO_MARKERS + LARGE_FILES) is no higher
#                        than the stored reading from 30 or more days before --as-of
#                        (scripts/lib/debt-trend.sh). Its measured value is the packages behind
#                        plus the debt items added since that reading (none when the count fell
#                        or held), so with the default threshold 0 it misses when either half
#                        does. Either half not covered makes the line not covered.
#
# The run: `osv-scanner scan source --format json --all-packages -r <repo>`. OSV-Scanner reads
# the lockfiles it supports itself (https://google.github.io/osv-scanner/supported-languages-and-lockfiles/:
# bun.lock, package-lock.json, pnpm-lock.yaml, yarn.lock; deps.json, packages.config,
# packages.lock.json), skipping files .gitignore ignores (its --no-ignore flag turns that off,
# https://github.com/google/osv-scanner/blob/main/cmd/osv-scanner/scan/source/command.go).
# --all-packages lists every package, vulnerable or not (https://google.github.io/osv-scanner/usage/),
# as results[].packages[].package {name, version, ecosystem}; each package's groups[] is one
# vulnerability with its aliases merged, and groups[].max_severity is the highest CVSS base
# score of the group's records, as text with one decimal, or empty when none carries a CVSS
# vector (https://github.com/google/osv-scanner/blob/main/internal/grouper/build.go). Exit codes
# (https://google.github.io/osv-scanner/output/): 0 packages and no vulnerability, 1 packages and
# vulnerabilities, 127 a general error, 128 no packages found.
#
# Rules:
#   - Off or n/a reads `not covered — off ...` or `skipped — <reason>`, and runs nothing: no
#     project's package list goes to OSV or deps.dev until the project turns a dimension on.
#   - A group with no CVSS score is counted (security fails closed, docs/quality-programme-design.md § When applies_when misfires).
#   - One group in one package@version that several lockfiles list is counted once.
#   - OSV-Scanner reads lockfiles, not manifests. A tracked or unignored .csproj, .fsproj or
#     .vbproj with no packages.lock.json or packages.config beside it, or a package.json with no
#     bun.lock, package-lock.json, pnpm-lock.yaml or yarn.lock in its folder, or in a folder above
#     that declares it a workspace (a `workspaces` pattern in that folder's package.json or a
#     `packages` pattern in its pnpm-workspace.yaml), is a manifest whose packages were not read.
#     A root lockfile does not cover a separate project nested below it. A pyproject.toml that
#     lists dependencies, with no uv.lock, poetry.lock, pdm.lock, Pipfile.lock, pylock.toml or
#     requirements.txt beside it, is the same: OSV-Scanner's Python files are those lockfiles and
#     requirements.txt, and it does not read pyproject.toml
#     (https://google.github.io/osv-scanner/supported-languages-and-lockfiles/). supply-chain
#     reads not covered, with the fix; freshness names it on a `not counted:` line and counts
#     the rest.
#   - No osv-scanner, a major version other than 2, exit 127, exit 128, output that is not its
#     JSON, no curl or jq, or deps.dev unreachable, reads `not covered — <why>`, never a pass.
#   - The debt trend: no --as-of, structure-scan.sh unable to count, no sparkle-readings branch
#     (fetched from origin when there is one), or no stored line with a debt count dated 30 or
#     more days before --as-of, reads `not covered — ...debt trend: <why>`, never a pass. The
#     count is still printed on the counts line, so the record step stores it for next month.
#
# Usage:
#   dependency-audit.sh [--quality <quality.md>] [--as-of <YYYY-MM-DD>] <repo>
#       --quality is the project's quality.md, as scripts/quality-evidence.sh takes it (left out:
#       the topology check's own default, .sparkle/quality.md in the current directory).
#       --as-of is the run's UTC date, passed by the caller (the generated nightly workflow
#       passes `date -u +%Y-%m-%d`); the debt trend counts 30 days back from it. Never read from
#       a clock here. Left out, the trend half is not covered.
#       Prints `vulnerability:`, `behind:`, `not counted:` and `debt:` lines, one summary line per
#       dimension read, `tech-debt-freshness counts: debt=<n> todo=<n> large=<n>[ behind=<n>]`
#       when the debt was counted (scripts/readings-record.sh stores it on the reading's line),
#       then the two evidence lines (docs/quality-programme-design.md § Evidence lines), supply-chain first:
#         <id> | <mode> | <checker> | <measured> | <threshold> | <result>
#       Exit 0 when every line read passes (or none is on), 1 when one fails, 2 when one that is
#       on is not covered, or on a usage error.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.

set -uo pipefail

die() { printf 'dependency-audit: %s\n' "$1" >&2; exit 2; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOPO="$SCRIPT_DIR/quality-topology-check.sh"
# shellcheck source=lib/deps-dev.sh
. "$SCRIPT_DIR/lib/deps-dev.sh"
# shellcheck source=lib/readings.sh
. "$SCRIPT_DIR/lib/readings.sh"
# shellcheck source=lib/debt-trend.sh
. "$SCRIPT_DIR/lib/debt-trend.sh"
# shellcheck source=lib/pins.sh
. "$SCRIPT_DIR/lib/pins.sh"

USAGE="usage: dependency-audit.sh [--quality <quality.md>] [--as-of <YYYY-MM-DD>] <repo>"
QUALITY="" ROOT="" AS_OF=""
while [ $# -gt 0 ]; do
  case "$1" in
    --quality) [ $# -ge 2 ] && [ -n "$2" ] || die "--quality takes a file"; QUALITY="$2"; shift 2 ;;
    --as-of) [ $# -ge 2 ] && [ -n "$2" ] || die "--as-of takes a date, YYYY-MM-DD"; AS_OF="$2"; shift 2 ;;
    -*) die "unknown flag '$1' — the flags are --quality and --as-of; there is no override" ;;
    *) [ -z "$ROOT" ] || die "one repo only — $USAGE"; ROOT="$1"; shift ;;
  esac
done
[ -n "$ROOT" ] || die "$USAGE"
[ -d "$ROOT" ] || die "not a directory: $ROOT"
[ -z "$QUALITY" ] || [ -f "$QUALITY" ] || die "quality.md not found: $QUALITY"
[ -z "$AS_OF" ] || readings_date_ok "$AS_OF" || die "--as-of '$AS_OF' is not a real date written YYYY-MM-DD"
ROOT=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || die "not a git repository: $ROOT"

eff=$(bash "$TOPO" --effective ${QUALITY:+"$QUALITY"} 2>&1 < /dev/null); rc=$?
[ "$rc" -eq 0 ] || die "the project's quality.md fails scripts/quality-topology-check.sh (exit $rc) — run it for the reasons"
eff=$(printf '%s\n' "$eff" | tr -d '\r')

# --- which of the two are on -------------------------------------------------------------
declare -A MODE=() THR=() CHK=() LINE=() ON=()
IDS=(supply-chain tech-debt-freshness)
for id in "${IDS[@]}"; do
  row=$(printf '%s\n' "$eff" | awk -F'\t' -v id="$id" '$1 == id')
  [ -n "$row" ] || die "$id is not in the registry's effective topology"
  IFS=$'\t' read -r _ mode src thr chk _ <<< "$row"
  MODE[$id]="$mode" THR[$id]="$thr" CHK[$id]="${chk%%,*}"
  case "$mode" in
    off)
      if [ "$src" = named ]; then why="off in quality.md"; else why="off by default"; fi
      LINE[$id]="$id | off | ${CHK[$id]} | - | $thr | not covered — $why" ;;
    n/a*) LINE[$id]="$id | n/a | ${CHK[$id]} | - | - | skipped — ${mode#n/a — }" ;;
    *) ON[$id]=1 ;;
  esac
done

nc() { LINE[$1]="$1 | ${MODE[$1]} | ${CHK[$1]} | - | ${THR[$1]} | not covered — $2"; }
nc_on() { local id; for id in "${IDS[@]}"; do [ -z "${ON[$id]+x}" ] || [ -n "${LINE[$id]+x}" ] || nc "$id" "$1"; done; }
measured() {
  local r=pass
  [ "$2" -le "${THR[$1]}" ] || r=fail
  LINE[$1]="$1 | ${MODE[$1]} | ${CHK[$1]} | $2 | ${THR[$1]} | $r"
}

# trend_join -- tech-debt-freshness's line from both halves: the dependency half's line as the
# freshness section left it, and the debt trend's growth or reason (docs/quality-programme-design.md § The tech-debt trend, nightly).
trend_join() {
  local id=tech-debt-freshness add
  [ -n "${LINE[$id]+x}" ] || nc "$id" "the dependency half was not read"
  case "${LINE[$id]}" in
    *"| not covered — "*) [ -z "$TREND_WHY" ] || LINE[$id]="${LINE[$id]}; debt trend: $TREND_WHY" ;;
    *)
      if [ -n "$TREND_WHY" ]; then
        nc "$id" "debt trend: $TREND_WHY"
      else
        add=$TREND_GROWTH; [ "$add" -gt 0 ] || add=0
        printf 'tech-debt-freshness: %s package(s) behind + %s debt item(s) added = %s\n' "$DEPS_BEHIND" "$add" "$((DEPS_BEHIND + add))"
        measured "$id" "$((DEPS_BEHIND + add))"
      fi ;;
  esac
}

finish() {
  local id ex=0 l
  if [ -n "${ON[tech-debt-freshness]+x}" ]; then
    for l in ${TREND_MSG[@]+"${TREND_MSG[@]}"}; do printf '%s\n' "$l"; done
    trend_join
    [ -z "$DT_DEBT" ] || printf 'tech-debt-freshness counts: debt=%s todo=%s large=%s%s\n' \
      "$DT_DEBT" "$((10#$DT_TODO))" "$((10#$DT_LARGE))" "${DEPS_BEHIND:+ behind=$DEPS_BEHIND}"
  fi
  for id in "${IDS[@]}"; do printf '%s\n' "${LINE[$id]}"; done
  for id in "${IDS[@]}"; do
    [ -n "${ON[$id]+x}" ] || continue
    case "${LINE[$id]}" in
      *"| not covered — "*) ex=2 ;;
      *"| fail") [ "$ex" -eq 2 ] || ex=1 ;;
    esac
  done
  exit "$ex"
}

[ "${#ON[@]}" -gt 0 ] || finish

# --- the debt trend: tech-debt-freshness's second half (docs/quality-programme-design.md § The tech-debt trend, nightly) -------------------------------
# Read before OSV-Scanner runs, so a night that cannot read the dependencies still counts the
# debt, and the record step stores the count for a later night to compare with.
TREND_WHY="" TREND_GROWTH="" TREND_MSG=() DEPS_BEHIND="" DT_DEBT=""
if [ -n "${ON[tech-debt-freshness]+x}" ]; then
  if ! dt_now "$ROOT"; then
    TREND_WHY="$DT_WHY"
  else
    TREND_MSG+=("debt: $DT_DEBT now — $DT_TODO TODO/FIXME/HACK/XXX marker(s), $DT_LARGE source file(s) over $DT_LIMIT lines")
    if [ -z "$AS_OF" ]; then
      TREND_WHY="no --as-of date, so there is no day to count $DT_WINDOW days back from"
    elif ! dt_branch "$ROOT" || ! dt_then "$ROOT" "$DT_REF" "$AS_OF"; then
      TREND_WHY="$DT_WHY"
    else
      TREND_GROWTH=$((DT_DEBT - DT_THEN))
      if [ "$TREND_GROWTH" -gt 0 ]; then w="up $TREND_GROWTH"
      elif [ "$TREND_GROWTH" -lt 0 ]; then w="down $((0 - TREND_GROWTH))"
      else w="unchanged"; fi
      TREND_MSG+=("debt: $DT_THEN on $DT_THEN_DATE (run $DT_THEN_RUN), $DT_THEN_AGE day(s) before $AS_OF — $w")
    fi
  fi
fi

# --- supply-chain's bar, from its standard -------------------------------------------------
MIN="" MINW=""
if [ -n "${ON[supply-chain]+x}" ]; then
  std=$(bash "$TOPO" --standard supply-chain ${QUALITY:+"$QUALITY"} 2>/dev/null < /dev/null | tr -d '\r')
  n=$(printf '%s\n' "$std" | grep -oE '(^|[^[:alnum:]_-])min-severity=[a-z]+' | wc -l | tr -d ' ')
  w=$(printf '%s\n' "$std" | grep -oE 'min-severity=[a-z]+' | head -n 1); w="${w#min-severity=}"
  case "$n:$w" in
    1:low) MIN=0.1 ;; 1:medium) MIN=4.0 ;; 1:high) MIN=7.0 ;; 1:critical) MIN=9.0 ;;
  esac
  MINW="$w"
  [ -n "$MIN" ] || nc supply-chain "supply-chain's standard names no min-severity=<low|medium|high|critical> once (it reads '$std'), so there is no bar to count against"
fi

# --- manifests OSV-Scanner cannot read: no lockfile ----------------------------------------
declare -A PRESENT=()
FILES=()
while IFS= read -r -d '' f; do
  [ -n "$f" ] || continue
  case "/$f" in */node_modules/*) continue ;; esac
  FILES+=("$f"); PRESENT[$f]=1
done < <(git -C "$ROOT" ls-files -z --cached --others --exclude-standard 2>/dev/null | sort -zu)
dir_of() { case "$1" in */*) printf '%s/' "${1%/*}" ;; esac; }
# workspace_patterns <folder with trailing slash or ""> -- the workspace patterns the folder
# declares: `workspaces` in its package.json (a list, or an object with a `packages` list) and
# `packages` in its pnpm-workspace.yaml. Prints nothing when it declares none.
workspace_patterns() {
  command -v jq >/dev/null 2>&1 && jq -r '(.workspaces // empty) | if type == "array" then .[] else (.packages // [])[] end | strings' "$ROOT/${1}package.json" 2>/dev/null | tr -d '\r'
  if [ -n "${PRESENT[${1}pnpm-workspace.yaml]+x}" ]; then
    awk '{ sub(/\r$/, "") }
         /^packages:/ { inp = 1; next }
         /^[^ \t#-]/ { inp = 0 }
         inp && /^[ \t]*-[ \t]*/ { v = $0; sub(/^[ \t]*-[ \t]*/, "", v); sub(/[ \t]*#.*$/, "", v); gsub(/^["\047]|["\047]$/, "", v); if (v != "") print v }' "$ROOT/${1}pnpm-workspace.yaml" 2>/dev/null
  fi
}
# in_workspace <folder above, with trailing slash or ""> <package folder, no trailing slash> --
# succeeds when the folder above lists the package folder as a workspace. A pattern's * stands for
# one folder name, ** for any depth; a ! pattern takes folders back out.
in_workspace() {
  local base="$1" rel="${2#"$1"}" pat neg hit=1 n
  while IFS= read -r pat; do
    [ -n "$pat" ] || continue
    neg=0; case "$pat" in '!'*) neg=1; pat="${pat#!}" ;; esac
    pat="${pat#./}"; pat="${pat%/}"
    if [[ "$pat" == *'**'* ]]; then
      # shellcheck disable=SC2053  # the pattern is the point
      [[ "$rel" == ${pat//\*\*/*} ]] || continue
    else
      n="${pat//[^\/]/}"
      [ "${#n}" = "$(printf '%s' "${rel//[^\/]/}" | wc -c | tr -d ' ')" ] || continue
      # shellcheck disable=SC2053
      [[ "$rel" == $pat ]] || continue
    fi
    if [ "$neg" = 1 ]; then hit=1; else hit=0; fi
  done < <(workspace_patterns "$base")
  return "$hit"
}
UNLOCKED=() UNLOCKED_WHY=()
for f in ${FILES[@]+"${FILES[@]}"}; do
  [ -f "$ROOT/$f" ] || continue
  case "$f" in
    *.csproj|*.fsproj|*.vbproj)
      d=$(dir_of "$f")
      if [ -z "${PRESENT[${d}packages.lock.json]+x}" ] && [ -z "${PRESENT[${d}packages.config]+x}" ]; then
        UNLOCKED+=("$f")
        UNLOCKED_WHY+=("$f has no packages.lock.json or packages.config beside it, so OSV-Scanner cannot read its packages: set <RestorePackagesWithLockFile>true</RestorePackagesWithLockFile> in it, run dotnet restore and commit packages.lock.json")
      fi ;;
    package.json|*/package.json)
      # BUG-503: a lockfile in the package's own folder covers it; one further up covers it only
      # when that folder declares the package a workspace.
      own=$(dir_of "$f"); d="$own"; found=0
      while :; do
        for l in bun.lock package-lock.json pnpm-lock.yaml yarn.lock; do
          if [ -n "${PRESENT[${d}$l]+x}" ] && { [ "$d" = "$own" ] || in_workspace "$d" "${own%/}"; }; then found=1; break 2; fi
        done
        [ -n "$d" ] || break
        d="${d%/}"; d=$(dir_of "$d")
      done
      if [ "$found" = 0 ]; then
        UNLOCKED+=("$f")
        UNLOCKED_WHY+=("$f has no lockfile OSV-Scanner reads (bun.lock, package-lock.json, pnpm-lock.yaml, yarn.lock) in its folder, or in a folder above that lists it as a workspace, so its packages were not read: run the package manager's install and commit the lockfile")
      fi ;;
    pyproject.toml|*/pyproject.toml)
      # CR-500: OSV-Scanner reads Python lockfiles and requirements.txt, not pyproject.toml.
      d=$(dir_of "$f")
      if grep -Eq '^[[:space:]]*dependencies[[:space:]]*=[[:space:]]*\[[[:space:]]*([^][:space:]]|$)|^\[(tool\.poetry\.(group\.[^]]+\.)?dependencies|dependency-groups)\]' "$ROOT/$f" 2>/dev/null; then
        have=0
        for l in uv.lock poetry.lock pdm.lock Pipfile.lock pylock.toml requirements.txt; do
          [ -n "${PRESENT[${d}$l]+x}" ] && have=1
        done
        if [ "$have" = 0 ]; then
          UNLOCKED+=("$f")
          UNLOCKED_WHY+=("$f lists dependencies but has no uv.lock, poetry.lock, pdm.lock, Pipfile.lock, pylock.toml or requirements.txt beside it, and OSV-Scanner does not read pyproject.toml, so its packages were not read: lock them (uv lock, poetry lock, pdm lock) and commit the lockfile")
        fi
      fi ;;
  esac
done

# --- the one OSV-Scanner run ---------------------------------------------------------------
command -v jq >/dev/null 2>&1 || { nc_on "jq not found, so OSV-Scanner's JSON could not be read"; finish; }
if ! command -v osv-scanner >/dev/null 2>&1; then
  nc_on "osv-scanner not found: install OSV-Scanner v2 (go install ${OSV_SCANNER_MOD}, or https://google.github.io/osv-scanner/installation/)"
  finish
fi
ver=$(osv-scanner --version 2>&1 < /dev/null | tr -d '\r' | sed -n 's/^osv-scanner version: v\{0,1\}\([0-9][0-9.]*\).*/\1/p' | head -n 1)
if [ "${ver%%.*}" != 2 ]; then
  nc_on "osv-scanner ${ver:-of an unknown version} is not major version 2, the one supply-chain's standard pins"
  finish
fi
OUT=$(mktemp "${TMPDIR:-/tmp}/osv-out.XXXXXX") || die "cannot make a temp file"
ERR=$(mktemp "${TMPDIR:-/tmp}/osv-err.XXXXXX") || die "cannot make a temp file"
trap 'rm -f "$OUT" "$ERR"' EXIT
osv-scanner scan source --format json --all-packages -r "$ROOT" > "$OUT" 2> "$ERR" < /dev/null; orc=$?
case "$orc" in
  0|1)
    if ! jq -e 'type == "object" and ((.results // []) | type) == "array"' "$OUT" > /dev/null 2>&1; then
      nc_on "osv-scanner's output is not its JSON (exit $orc)"; finish
    fi ;;
  128)
    if [ -n "${ON[supply-chain]+x}" ] && [ -z "${LINE[supply-chain]+x}" ] && [ "${#UNLOCKED[@]}" -gt 0 ]; then
      nc supply-chain "${UNLOCKED_WHY[0]}"
    fi
    nc_on "no lockfile OSV-Scanner reads was found (bun.lock, package-lock.json, pnpm-lock.yaml, yarn.lock, packages.lock.json, packages.config, deps.json; OSV-Scanner exit 128)"
    finish ;;
  *) nc_on "osv-scanner exited $orc: $(tr -d '\r' < "$ERR" | grep -v '^[[:space:]]*$' | head -n 1)"; finish ;;
esac

# One row per package: ecosystem, name, version (tab-separated, deduplicated).
PKGS=$(jq -r '.results[]?.packages[]?.package | [.ecosystem // "", .name // "", .version // ""] | @tsv' "$OUT" | tr -d '\r' | sort -u)
NPKG=0; [ -z "$PKGS" ] || NPKG=$(printf '%s\n' "$PKGS" | wc -l | tr -d ' ')

# --- supply-chain ----------------------------------------------------------------------------
if [ -n "${ON[supply-chain]+x}" ] && [ -z "${LINE[supply-chain]+x}" ]; then
  if [ "${#UNLOCKED[@]}" -gt 0 ]; then
    more=""; [ "${#UNLOCKED[@]}" -eq 1 ] || more=" (and $(( ${#UNLOCKED[@]} - 1 )) more manifest(s) like it)"
    nc supply-chain "${UNLOCKED_WHY[0]}$more"
  else
    VULN=0
    while IFS=$'\t' read -r eco name ver ids score; do
      [ -n "$eco$name$ids" ] || continue
      if [[ "$score" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
        awk -v s="$score" -v m="$MIN" 'BEGIN { exit !(s + 0 >= m + 0) }' || continue
        printf 'vulnerability: %s %s@%s — %s (CVSS %s)\n' "$eco" "$name" "$ver" "$ids" "$score"
      else
        printf 'vulnerability: %s %s@%s — %s (no CVSS score: counted, as a security reading fails closed)\n' "$eco" "$name" "$ver" "$ids"
      fi
      VULN=$((VULN + 1))
    done < <(jq -r '.results[]?.packages[]? as $p | $p.groups[]?
                    | [$p.package.ecosystem // "", $p.package.name // "", $p.package.version // "",
                       ((.ids // []) | join(",")), (.max_severity // "" | tostring)] | @tsv' "$OUT" \
             | tr -d '\r' | sort -u)
    printf 'supply-chain: %s vulnerability group(s) at or above %s (CVSS %s) among %s package(s)\n' "$VULN" "$MINW" "$MIN" "$NPKG"
    measured supply-chain "$VULN"
  fi
fi

# --- tech-debt-freshness ---------------------------------------------------------------------
if [ -n "${ON[tech-debt-freshness]+x}" ] && [ -z "${LINE[tech-debt-freshness]+x}" ]; then
  if ! command -v curl >/dev/null 2>&1; then
    nc tech-debt-freshness "curl not found, so deps.dev could not be asked"
  else
    declare -A DEFAULT_OF=() WHY_OF=() OTHER_ECO=()
    BEHIND=0 CHECKED=0 SKIP=0 OTHER=0 BROKE=""
    for u in ${UNLOCKED[@]+"${UNLOCKED[@]}"}; do
      printf 'not counted: %s — no %s beside it\n' "$u" \
        "$(case "$u" in *.json) printf 'lockfile OSV-Scanner reads that covers it' ;; *.toml) printf 'Python lockfile or requirements.txt' ;; *) printf 'packages.lock.json or packages.config' ;; esac)"
    done
    while IFS=$'\t' read -r eco name ver; do
      [ -n "$eco$name" ] || continue
      if ! sys=$(dd_system "$eco"); then OTHER=$((OTHER + 1)); OTHER_ECO[${eco:-unknown}]=1; continue; fi
      if ! imaj=$(dd_major "$ver"); then
        printf 'not counted: %s %s@%s — version %s is not semver-shaped\n' "$eco" "$name" "$ver" "$ver"
        SKIP=$((SKIP + 1)); continue
      fi
      key="$sys/$name"
      if [ -z "${DEFAULT_OF[$key]+x}" ]; then
        dd_default "$sys" "$name"; drc=$?
        if [ "$drc" -eq 2 ]; then BROKE="$DD_WHY"; break; fi
        DEFAULT_OF[$key]="$DD_DEFAULT" WHY_OF[$key]="$DD_WHY"
      fi
      def="${DEFAULT_OF[$key]}"
      if [ -z "$def" ]; then
        printf 'not counted: %s %s@%s — %s\n' "$eco" "$name" "$ver" "${WHY_OF[$key]}"
        SKIP=$((SKIP + 1)); continue
      fi
      if ! dmaj=$(dd_major "$def"); then
        printf "not counted: %s %s@%s — deps.dev's default version %s is not semver-shaped\n" "$eco" "$name" "$ver" "$def"
        SKIP=$((SKIP + 1)); continue
      fi
      CHECKED=$((CHECKED + 1))
      if [ "$dmaj" -gt "$imaj" ]; then
        printf "behind: %s %s@%s — deps.dev's default is %s, %s major version(s) ahead\n" "$eco" "$name" "$ver" "$def" "$((dmaj - imaj))"
        BEHIND=$((BEHIND + 1))
      fi
    done <<< "$PKGS"
    if [ "$OTHER" -gt 0 ]; then
      printf 'not counted: %s package(s) outside npm and NuGet, the ecosystems this reading supports (%s)\n' \
        "$OTHER" "$(printf '%s\n' "${!OTHER_ECO[@]}" | LC_ALL=C sort | paste -sd, - | sed 's/,/, /g')"
    fi
    SKIP=$((SKIP + OTHER))
    if [ -n "$BROKE" ]; then
      nc tech-debt-freshness "$BROKE"
    elif [ "$CHECKED" -eq 0 ]; then
      nc tech-debt-freshness "no package could be checked ($SKIP not counted)"
    else
      printf 'tech-debt-freshness: %s of %s checked package(s) are a major version or more behind; %s not counted\n' "$BEHIND" "$CHECKED" "$SKIP"
      DEPS_BEHIND="$BEHIND"
      measured tech-debt-freshness "$BEHIND"
    fi
  fi
fi

finish
