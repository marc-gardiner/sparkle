#!/usr/bin/env bash
# Tests for the dependency audit (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md
# § The dependency audit, nightly): scripts/dependency-audit.sh, which runs OSV-Scanner once over the project's lockfiles
# and reads two dimensions from that run: supply-chain (the vulnerability groups at or above the
# standard's min-severity) and tech-debt-freshness (npm and NuGet packages a major version or
# more behind deps.dev's default version, through scripts/lib/deps-dev.sh); the topology check's `scheduled` rule, which keeps a
# scheduled dimension from being enforced while its readings have no home; and --propose, which
# must not recommend either.
#
# Nothing here touches the network. `osv-scanner` and `curl` are stubs at the front of PATH:
# the osv-scanner stub prints the file OSV_JSON names and exits OSV_RC; the curl stub answers a
# deps.dev GetPackage URL from $DEPS/<system>/<url-encoded name>.json (HTTP 404 when there is no
# such file), and fails like an unreachable host when DEPS_DOWN is set. The JSON follows the
# sample on https://google.github.io/osv-scanner/output/: results[].source, then
# results[].packages[] with package {name, version, ecosystem} and groups[] {ids, aliases,
# max_severity}.
#
# The debt trend (docs/quality-programme-design.md § The tech-debt trend, nightly), tech-debt-freshness's second half, runs scripts/structure-scan.sh for
# real and reads real sparkle-readings branches: a bare origin whose branch the real record step
# (scripts/readings-record.sh) wrote, or a local branch when there is no origin. Every date comes
# from --as-of; nothing reads the clock.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
AUDIT="$REPO_ROOT/scripts/dependency-audit.sh"
TOPO="$REPO_ROOT/scripts/quality-topology-check.sh"
TAB=$'\t'

STUB=$(mktemp -d "$TEST_TMP/stub.XXXXXX")
LOG="$TEST_TMP/calls.log"
cat > "$STUB/osv-scanner" <<'EOF'
#!/usr/bin/env bash
if [ "${1:-}" = --version ]; then printf 'osv-scanner version: %s\n' "${OSV_VERSION:-2.7.0}"; exit 0; fi
printf 'osv-scanner %s\n' "$*" >> "$LOG"
[ -z "${OSV_ERR:-}" ] || printf '%s\n' "$OSV_ERR" >&2
[ -z "${OSV_JSON:-}" ] || cat "$OSV_JSON"
exit "${OSV_RC:-0}"
EOF
cat > "$STUB/curl" <<'EOF'
#!/usr/bin/env bash
out="" url=""
while [ $# -gt 0 ]; do
  case "$1" in
    -o) out="$2"; shift 2 ;;
    -w|--max-time) shift 2 ;;
    -*) shift ;;
    *) url="$1"; shift ;;
  esac
done
printf 'curl %s\n' "$url" >> "$LOG"
if [ -n "${DEPS_DOWN:-}" ]; then printf 'curl: (6) Could not resolve host: api.deps.dev\n' >&2; exit 6; fi
if [ -n "${DEPS_CODE:-}" ]; then printf '{}' > "$out"; printf '%s' "$DEPS_CODE"; exit 0; fi
rest="${url#https://api.deps.dev/v3/systems/}"
f="$DEPS/${rest%%/*}/${rest##*/packages/}.json"
if [ -f "$f" ]; then cat "$f" > "$out"; printf '200'; else printf '{"code":5}' > "$out"; printf '404'; fi
exit 0
EOF
chmod +x "$STUB/osv-scanner" "$STUB/curl"
export LOG
DEPS="$TEST_TMP/depsdev"; export DEPS

# mk_bun -- R, a Bun project: package.json and bun.lock, committed.
mk_bun() {
  R=$(mk_repo)
  printf '{"name":"app"}\n' > "$R/package.json"
  printf '{"lockfileVersion":1}\n' > "$R/bun.lock"
  git -C "$R" add -A && git -C "$R" commit -qm deps
  rm -f "$LOG"
}
# mk_nuget [no-lock] -- R, a .NET project: Api/Api.csproj and, unless no-lock, its packages.lock.json.
mk_nuget() {
  R=$(mk_repo)
  mkdir -p "$R/Api"
  printf '<Project Sdk="Microsoft.NET.Sdk"/>\n' > "$R/Api/Api.csproj"
  [ "${1:-}" = no-lock ] || printf '{"version":1}\n' > "$R/Api/packages.lock.json"
  git -C "$R" add -A && git -C "$R" commit -qm deps
  rm -f "$LOG"
}

# mk_q <supply-chain mode> <tech-debt-freshness mode> [supply-chain standard] -- Q, a quality.md.
mk_q() {
  Q=$(mktemp "$TEST_TMP/quality.XXXXXX")
  { printf '# Quality\n\n```yaml\ndimensions:\n'
    printf '  - id: supply-chain\n    mode: %s\n' "$1"
    [ -z "${3:-}" ] || printf '    standard: "%s"\n' "$3"
    printf '  - id: tech-debt-freshness\n    mode: %s\n' "$2"
    printf '```\n'; } > "$Q"
}

# grp <id> <max_severity> -- one group; pkg <ecosystem> <name> <version> [groups] -- one package.
grp() { printf '{"ids":["%s"],"aliases":["%s"],"max_severity":"%s"}' "$1" "$1" "$2"; }
pkg() {
  local g=""; [ -z "${4:-}" ] || g=",\"vulnerabilities\":[{\"id\":\"x\",\"aliases\":[]}],\"groups\":[$4]"
  printf '{"package":{"name":"%s","version":"%s","ecosystem":"%s"}%s}' "$2" "$3" "$1" "$g"
}
# osv <lockfile path> <package>... -- the JSON the stub prints: one result for that lockfile.
osv() {
  local path="$1" IFS=,; shift
  OSV_JSON=$(mktemp "$TEST_TMP/osv.XXXXXX")
  printf '{"results":[{"source":{"path":"%s","type":"lockfile"},"packages":[%s]}]}\n' "$path" "$*" > "$OSV_JSON"
  export OSV_JSON
}
osv_raw() { OSV_JSON=$(mktemp "$TEST_TMP/osv.XXXXXX"); printf '%s\n' "$1" > "$OSV_JSON"; export OSV_JSON; }

# dd <system> <encoded name> <default version> -- a deps.dev GetPackage answer.
dd() {
  mkdir -p "$DEPS/$1"
  printf '{"versions":[{"versionKey":{"version":"0.0.1"},"isDefault":false},{"versionKey":{"version":"%s"},"isDefault":true}]}\n' "$3" > "$DEPS/$1/$2.json"
}

run_audit() { OUTPUT=$(PATH="$STUB:$PATH" bash "$AUDIT" "$@" 2>&1); STATUS=$?; }

REC="$REPO_ROOT/scripts/readings-record.sh"
AS_OF=2026-11-08
TD_PASS='tech-debt-freshness | advise | scripts/lib/deps-dev.sh | 0 | 0 | pass'

# writer -- R gets a bare origin (once), and WR a second clone of it that past nights' record
# steps ran in. R itself never fetches the readings branch, as a CI checkout of one commit does
# not have it: the audit must fetch it.
writer() {
  local o
  if ! git -C "$R" remote get-url origin > /dev/null 2>&1; then
    o=$(mktemp -d "$TEST_TMP/origin.XXXXXX"); git init -q --bare "$o"
    git -C "$o" symbolic-ref HEAD refs/heads/main
    git -C "$R" remote add origin "$o"
    git -C "$R" push -q origin HEAD:refs/heads/main
    WR=$(mktemp -d "$TEST_TMP/writer.XXXXXX"); git clone -q "$o" "$WR"
    git -C "$WR" config user.email "test@example.invalid"; git -C "$WR" config user.name "Sparkle Test"
  fi
}
# rec_line <date> <run> <file> -- one past night's record step, in the writer clone.
rec_line() {
  writer
  (cd "$WR" && bash "$REC" --date "$1" --run "$2" --from "$3" tech-debt-freshness > /dev/null 2>&1) \
    || _no "the record step could not store the $1 reading"
}
# stored <date> <counts or -> [<date> <counts or ->...] -- origin's sparkle-readings branch gets
# one tech-debt-freshness line per pair, written by the real record step; `-` records a line
# with no counts (the shape before docs/quality-programme-design.md § The tech-debt trend, nightly).
stored() {
  local f
  while [ $# -ge 2 ]; do
    f=$(mktemp "$TEST_TMP/rec.XXXXXX")
    { printf '%s\n' "$TD_PASS"; [ "$2" = - ] || printf 'tech-debt-freshness counts: %s\n' "$2"; } > "$f"
    rec_line "$1" "r$1" "$f"
    shift 2
  done
}

# debt <todos> <large files> -- commits src/debt.ts with that many TODO lines, and that many
# source files of 501 lines (one over structure-scan.sh's default limit of 500).
debt() {
  local i
  mkdir -p "$R/src"
  : > "$R/src/debt.ts"
  for ((i = 0; i < $1; i++)); do printf '// TODO: item %s\n' "$i" >> "$R/src/debt.ts"; done
  for ((i = 0; i < $2; i++)); do awk 'BEGIN { for (n = 0; n < 501; n++) print "export const x" n " = " n }' > "$R/src/big$i.ts"; done
  git -C "$R" add -A && git -C "$R" commit -qm debt
}

# fresh_deps -- the deps half reads 0 behind: one npm package at deps.dev's default major.
fresh_deps() { dd npm left-pad 1.3.0; osv "$R/bun.lock" "$(pkg npm left-pad 1.0.0)"; }

# ---------------------------------------------------------------------------
# Off by default: nothing runs, nothing leaves the machine
# ---------------------------------------------------------------------------

t "both off (no quality.md names them): each line reads not covered — off, no tool or network call, exit 0"
  mk_bun
  osv "$R/bun.lock" "$(pkg npm a 1.0.0)"
  ( cd "$R" && run_audit "$R"; printf '%s\n' "$STATUS" > "$TEST_TMP/st"; printf '%s' "$OUTPUT" > "$TEST_TMP/out" )
  STATUS=$(cat "$TEST_TMP/st"); OUTPUT=$(cat "$TEST_TMP/out")
  expect_exit 0
  expect_out "supply-chain | off | scripts/dependency-audit.sh | - | 0 | not covered — off by default"
  expect_out "tech-debt-freshness | off | scripts/lib/deps-dev.sh | - | 0 | not covered — off by default"
  if [ -f "$LOG" ]; then _no "no osv-scanner or curl call while both are off" "$(cat "$LOG")"; else _ok; fi

t "off in quality.md says so; n/a reads skipped with its reason"
  mk_bun
  mk_q off "n/a — a vendored monorepo, dependencies reviewed by hand"
  run_audit --quality "$Q" "$R"
  expect_exit 0
  expect_out "supply-chain | off | scripts/dependency-audit.sh | - | 0 | not covered — off in quality.md"
  expect_out "tech-debt-freshness | n/a | scripts/lib/deps-dev.sh | - | - | skipped — a vendored monorepo, dependencies reviewed by hand"

# ---------------------------------------------------------------------------
# supply-chain: OSV-Scanner over the lockfiles
# ---------------------------------------------------------------------------

t "supply-chain (Bun): groups at or above high count, a group with no score counts (fail closed), medium does not; exit 1"
  mk_bun; mk_q advise off
  osv "$R/bun.lock" "$(pkg npm a 1.0.0 "$(grp GHSA-crit 9.8),$(grp GHSA-med 5.0),$(grp GHSA-noscore "")")" \
      "$(pkg npm b 2.0.0 "$(grp CVE-2024-7 7.0)")" "$(pkg npm c 3.0.0)"
  OSV_RC=1 run_audit --quality "$Q" "$R"
  expect_exit 1
  expect_out "vulnerability: npm a@1.0.0 — GHSA-crit (CVSS 9.8)"
  expect_out "vulnerability: npm a@1.0.0 — GHSA-noscore (no CVSS score: counted, as a security reading fails closed)"
  expect_out "vulnerability: npm b@2.0.0 — CVE-2024-7 (CVSS 7.0)"
  expect_no_out "GHSA-med"
  expect_out "supply-chain: 3 vulnerability group(s) at or above high (CVSS 7.0) among 3 package(s)"
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | 3 | 0 | fail"
  OUTPUT=$(cat "$LOG")
  expect_out "osv-scanner scan source --format json --all-packages -r $(git -C "$R" rev-parse --show-toplevel)"

t "supply-chain (NuGet packages.lock.json): a NuGet vulnerability counts like any other"
  mk_nuget; mk_q advise off
  osv "$R/Api/packages.lock.json" "$(pkg NuGet System.Text.Json 8.0.0 "$(grp GHSA-json 7.5)")"
  OSV_RC=1 run_audit --quality "$Q" "$R"
  expect_exit 1
  expect_out "vulnerability: NuGet System.Text.Json@8.0.0 — GHSA-json (CVSS 7.5)"
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | 1 | 0 | fail"

t "supply-chain: one vulnerability in a package two lockfiles list is counted once"
  mk_bun; mk_q advise off
  osv_raw "{\"results\":[{\"source\":{\"path\":\"a/bun.lock\"},\"packages\":[$(pkg npm a 1.0.0 "$(grp GHSA-crit 9.8)")]},{\"source\":{\"path\":\"b/bun.lock\"},\"packages\":[$(pkg npm a 1.0.0 "$(grp GHSA-crit 9.8)")]}]}"
  OSV_RC=1 run_audit --quality "$Q" "$R"
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | 1 | 0 | fail"

t "supply-chain: no vulnerability: 0, pass, exit 0"
  mk_bun; mk_q advise off
  osv "$R/bun.lock" "$(pkg npm a 1.0.0)"
  OSV_RC=0 run_audit --quality "$Q" "$R"
  expect_exit 0
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | 0 | 0 | pass"

t "supply-chain: the standard's min-severity sets the bar (critical leaves 8.9 out)"
  mk_bun; mk_q advise off "OSV-Scanner v2; min-severity=critical"
  osv "$R/bun.lock" "$(pkg npm a 1.0.0 "$(grp GHSA-crit 9.0),$(grp GHSA-high 8.9)")"
  OSV_RC=1 run_audit --quality "$Q" "$R"
  expect_exit 1
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | 1 | 0 | fail"
  expect_no_out "GHSA-high"

t "supply-chain: a standard that names no min-severity is not covered, never a pass"
  mk_bun; mk_q advise off "OSV-Scanner v2, high and above"
  osv "$R/bun.lock" "$(pkg npm a 1.0.0)"
  run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | - | 0 | not covered — supply-chain's standard names no min-severity="

t "OSV-Scanner finds no packages (exit 128): both not covered, naming the lockfiles it reads"
  mk_bun; mk_q advise advise
  osv_raw ''
  OSV_RC=128 run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | - | 0 | not covered — no lockfile OSV-Scanner reads was found"
  expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | - | 0 | not covered — no lockfile OSV-Scanner reads was found"

t "a general error (exit 127, the database unreachable): not covered, with its first line"
  mk_bun; mk_q advise off
  osv_raw ''
  OSV_RC=127 OSV_ERR="failed to query the OSV database: dial tcp: no such host" run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "not covered — osv-scanner exited 127: failed to query the OSV database: dial tcp: no such host"

t "an exit 1 with output that is not its JSON is not covered"
  mk_bun; mk_q advise off
  osv_raw 'not json'
  OSV_RC=1 run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | - | 0 | not covered — osv-scanner's output is not its JSON"

t "OSV-Scanner 1.x is not the pinned major version: not covered"
  mk_bun; mk_q advise off
  osv "$R/bun.lock" "$(pkg npm a 1.0.0)"
  OSV_VERSION=1.9.2 run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "not covered — osv-scanner 1.9.2 is not major version 2"

t "no osv-scanner on PATH: not covered, with the install line"
  mk_bun; mk_q advise advise
  dirs=""
  for c in bash git awk sed sort tr grep head tail mktemp dirname cat jq; do
    d=$(bin_dir_of "$c"); case ":$dirs:" in *":$d:"*) ;; *) dirs="$dirs${dirs:+:}$d" ;; esac
  done
  if PATH="$dirs" command -v osv-scanner >/dev/null 2>&1; then
    printf 'skip  no osv-scanner: one sits beside bash and jq here, so it cannot be left off PATH\n'
  else
    OUTPUT=$(PATH="$dirs" bash "$AUDIT" --quality "$Q" "$R" 2>&1); STATUS=$?
    expect_exit 2
    expect_out "supply-chain | advise | scripts/dependency-audit.sh | - | 0 | not covered — osv-scanner not found: install OSV-Scanner v2"
    expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | - | 0 | not covered — osv-scanner not found"
  fi

# ---------------------------------------------------------------------------
# A manifest with no lockfile is not read
# ---------------------------------------------------------------------------

t "a .csproj with no packages.lock.json: supply-chain not covered with the fix; freshness names it, counts the rest"
  mk_nuget no-lock; mk_q advise advise
  printf '{"name":"web"}\n' > "$R/package.json"; printf '{}\n' > "$R/bun.lock"
  git -C "$R" add -A && git -C "$R" commit -qm web
  dd npm left-pad 1.3.0
  osv "$R/bun.lock" "$(pkg npm left-pad 1.0.0)"
  stored 2026-10-01 debt=0
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 2
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | - | 0 | not covered — Api/Api.csproj has no packages.lock.json or packages.config beside it, so OSV-Scanner cannot read its packages: set <RestorePackagesWithLockFile>true</RestorePackagesWithLockFile> in it, run dotnet restore and commit packages.lock.json"
  expect_out "not counted: Api/Api.csproj — no packages.lock.json or packages.config beside it"
  expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | 0 | 0 | pass"

t "a package.json with no lockfile in its folder or above: supply-chain not covered"
  R=$(mk_repo); mk_q advise off
  printf '{"name":"app"}\n' > "$R/package.json"
  git -C "$R" add -A && git -C "$R" commit -qm deps
  osv_raw ''
  OSV_RC=128 run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "not covered — package.json has no lockfile OSV-Scanner reads (bun.lock, package-lock.json, pnpm-lock.yaml, yarn.lock) in its folder, or in a folder above that lists it as a workspace"

t "control: a workspace's package.json is covered by the root bun.lock"
  mk_bun; mk_q advise off
  printf '{"name":"app","workspaces":["packages/*"]}\n' > "$R/package.json"
  mkdir -p "$R/packages/ui"; printf '{"name":"ui"}\n' > "$R/packages/ui/package.json"
  git -C "$R" add -A && git -C "$R" commit -qm ws
  osv "$R/bun.lock" "$(pkg npm a 1.0.0)"
  run_audit --quality "$Q" "$R"
  expect_exit 0
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | 0 | 0 | pass"

t "a nested package.json the root declares no workspace for is not covered by the root lockfile (BUG-503)"
  mk_bun; mk_q advise off
  mkdir -p "$R/app"; printf '{"name":"app","dependencies":{"lodash":"4.17.15"}}\n' > "$R/app/package.json"
  git -C "$R" add -A && git -C "$R" commit -qm nested
  osv "$R/bun.lock" "$(pkg npm a 1.0.0)"
  run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | - | 0 | not covered — app/package.json has no lockfile"
  expect_no_out "| 0 | 0 | pass"

t "a workspace list that does not name the folder, and a ! pattern, leave it uncovered (BUG-503)"
  mk_bun; mk_q advise off
  printf '{"name":"app","workspaces":["packages/*","!packages/ui"]}\n' > "$R/package.json"
  mkdir -p "$R/packages/ui" "$R/tools/x"
  printf '{"name":"ui"}\n' > "$R/packages/ui/package.json"; printf '{"name":"x"}\n' > "$R/tools/x/package.json"
  git -C "$R" add -A && git -C "$R" commit -qm ws
  osv "$R/bun.lock" "$(pkg npm a 1.0.0)"
  run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "not covered — packages/ui/package.json has no lockfile"

t "a * pattern names one folder level: a package two levels down is not covered (BUG-503)"
  mk_bun; mk_q advise off
  printf '{"name":"app","workspaces":["packages/*"]}\n' > "$R/package.json"
  mkdir -p "$R/packages/a/inner"; printf '{"name":"inner"}\n' > "$R/packages/a/inner/package.json"
  git -C "$R" add -A && git -C "$R" commit -qm deep
  osv "$R/bun.lock" "$(pkg npm a 1.0.0)"
  run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "not covered — packages/a/inner/package.json has no lockfile"

t "a pnpm-workspace.yaml and the object form of workspaces cover the folders they list (BUG-503)"
  mk_bun; mk_q advise off
  rm -f "$R/bun.lock"; printf 'lockfileVersion: 9\n' > "$R/pnpm-lock.yaml"
  printf 'packages:\n  - "apps/**"\n  - libs/*\n' > "$R/pnpm-workspace.yaml"
  mkdir -p "$R/apps/web/deep" "$R/libs/a"
  printf '{"name":"w"}\n' > "$R/apps/web/deep/package.json"; printf '{"name":"a"}\n' > "$R/libs/a/package.json"
  git -C "$R" add -A && git -C "$R" commit -qm pnpm
  osv "$R/pnpm-lock.yaml" "$(pkg npm a 1.0.0)"
  run_audit --quality "$Q" "$R"
  expect_exit 0
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | 0 | 0 | pass"
  mk_bun; mk_q advise off
  printf '{"name":"app","workspaces":{"packages":["packages/*"]}}\n' > "$R/package.json"
  mkdir -p "$R/packages/ui"; printf '{"name":"ui"}\n' > "$R/packages/ui/package.json"
  git -C "$R" add -A && git -C "$R" commit -qm ws2
  osv "$R/bun.lock" "$(pkg npm a 1.0.0)"
  run_audit --quality "$Q" "$R"
  expect_exit 0

t "a pyproject.toml that lists dependencies with no lockfile beside it: supply-chain not covered (CR-500)"
  R=$(mk_repo); mk_q advise off
  printf '[project]\nname = "app"\ndependencies = [\n  "requests>=2",\n]\n' > "$R/pyproject.toml"
  printf 'pytest==8.0.0\n' > "$R/requirements-dev.txt"
  git -C "$R" add -A && git -C "$R" commit -qm py
  osv_raw '{"results":[{"source":{"path":"requirements-dev.txt","type":"lockfile"},"packages":[{"package":{"name":"pytest","version":"8.0.0","ecosystem":"PyPI"}}]}]}'
  run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "not covered — pyproject.toml lists dependencies but has no uv.lock, poetry.lock, pdm.lock, Pipfile.lock, pylock.toml or requirements.txt beside it"

t "control: a pyproject.toml with a uv.lock, or with no dependencies, is not flagged (CR-500)"
  R=$(mk_repo); mk_q advise off
  printf '[project]\nname = "app"\ndependencies = ["requests>=2"]\n' > "$R/pyproject.toml"
  printf 'version = 1\n' > "$R/uv.lock"
  mkdir -p "$R/tool"; printf '[tool.ruff]\nline-length = 100\n' > "$R/tool/pyproject.toml"
  git -C "$R" add -A && git -C "$R" commit -qm py
  osv "$R/uv.lock" "$(pkg PyPI requests 2.0.0)"
  run_audit --quality "$Q" "$R"
  expect_exit 0
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | 0 | 0 | pass"

t "control: an installed package's package.json under node_modules is never taken for a manifest"
  R=$(mk_repo); mk_q advise off
  mkdir -p "$R/web" "$R/node_modules/dep"
  printf '{"name":"web"}\n' > "$R/web/package.json"; printf '{}\n' > "$R/web/package-lock.json"
  git -C "$R" add -A && git -C "$R" commit -qm web
  printf '{"name":"dep"}\n' > "$R/node_modules/dep/package.json"
  osv "$R/web/package-lock.json" "$(pkg npm a 1.0.0)"
  run_audit --quality "$Q" "$R"
  expect_exit 0
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | 0 | 0 | pass"

# ---------------------------------------------------------------------------
# tech-debt-freshness: deps.dev's default version, npm and NuGet only
# ---------------------------------------------------------------------------

t "freshness: a package a major version or more behind deps.dev's default counts; the rest are named, not counted"
  mk_bun; mk_q off advise
  dd npm '%40colors%2Fcolors' 1.6.0
  dd npm left-pad 2.1.0
  dd nuget newtonsoft.json 13.0.3
  dd nuget castle.core 5.1.1
  osv "$R/bun.lock" "$(pkg npm @colors/colors 1.5.0)" "$(pkg npm left-pad 1.0.0)" "$(pkg npm left-pad 1.0.0)" \
      "$(pkg NuGet Newtonsoft.Json 9.0.1)" "$(pkg NuGet Castle.Core 5.0.0.0)" \
      "$(pkg PyPI requests 2.31.0)" "$(pkg Go github.com/x/y v1.0.0)" "$(pkg PyPI flask 3.0.0)" \
      "$(pkg npm fromgit deadbeef)" "$(pkg npm private-pkg 1.0.0)"
  stored 2026-10-01 debt=0
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 1
  expect_out "behind: npm left-pad@1.0.0 — deps.dev's default is 2.1.0, 1 major version(s) ahead"
  expect_out "behind: NuGet Newtonsoft.Json@9.0.1 — deps.dev's default is 13.0.3, 4 major version(s) ahead"
  expect_no_out "behind: npm @colors/colors"
  expect_no_out "behind: NuGet Castle.Core"
  expect_out "not counted: 3 package(s) outside npm and NuGet, the ecosystems this reading supports (Go, PyPI)"
  expect_no_out "requests"
  expect_out "not counted: npm fromgit@deadbeef — version deadbeef is not semver-shaped"
  expect_out "not counted: npm private-pkg@1.0.0 — deps.dev has no npm package private-pkg"
  expect_out "tech-debt-freshness: 2 of 4 checked package(s) are a major version or more behind; 5 not counted"
  expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | 2 | 0 | fail"
  OUTPUT=$(cat "$LOG")
  expect_out "curl https://api.deps.dev/v3/systems/npm/packages/%40colors%2Fcolors"
  expect_out "curl https://api.deps.dev/v3/systems/nuget/packages/newtonsoft.json"
  expect_no_out "systems/pypi"
  expect_no_out "systems/go"
  n=$(grep -c "packages/left-pad" "$LOG")
  [ "$n" = 1 ] && _ok || _no "left-pad, listed twice, is asked about once" "$n"

t "freshness: every checked package current: 0, pass, exit 0"
  mk_bun; mk_q off advise
  dd npm left-pad 1.3.0
  osv "$R/bun.lock" "$(pkg npm left-pad 1.0.0)"
  stored 2026-10-01 debt=0
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 0
  expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | 0 | 0 | pass"

t "freshness: deps.dev unreachable: not covered, never a pass"
  mk_bun; mk_q off advise
  osv "$R/bun.lock" "$(pkg npm left-pad 1.0.0)"
  DEPS_DOWN=1 run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | - | 0 | not covered — deps.dev could not be reached: curl: (6) Could not resolve host"

t "freshness: deps.dev answering an error (HTTP 500): not covered"
  mk_bun; mk_q off advise
  osv "$R/bun.lock" "$(pkg npm left-pad 1.0.0)"
  DEPS_CODE=500 run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "not covered — deps.dev answered HTTP 500 for npm left-pad"

t "freshness: nothing could be checked: not covered"
  mk_bun; mk_q off advise
  osv "$R/bun.lock" "$(pkg PyPI requests 2.31.0)" "$(pkg npm fromgit deadbeef)"
  run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | - | 0 | not covered — no package could be checked (2 not counted)"

# ---------------------------------------------------------------------------
# tech-debt-freshness's second half: the debt trend (docs/quality-programme-design.md § The tech-debt trend, nightly), 30 days back from --as-of
# ---------------------------------------------------------------------------

t "trend: debt lower than the reading 31 days old: down, pass; the counts line carries both halves"
  mk_bun; mk_q off advise; fresh_deps; debt 2 0
  stored 2026-10-08 debt=5
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 0
  expect_out "debt: 2 now — 2 TODO/FIXME/HACK/XXX marker(s), 0 source file(s) over 500 lines"
  expect_out "debt: 5 on 2026-10-08 (run r2026-10-08), 31 day(s) before 2026-11-08 — down 3"
  expect_out "tech-debt-freshness: 0 package(s) behind + 0 debt item(s) added = 0"
  expect_out "tech-debt-freshness counts: debt=2 todo=2 large=0 behind=0"
  expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | 0 | 0 | pass"

t "trend: debt equal to the reading 31 days old: unchanged, pass"
  mk_bun; mk_q off advise; fresh_deps; debt 2 0
  stored 2026-10-08 debt=2
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 0
  expect_out "— unchanged"
  expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | 0 | 0 | pass"

t "trend: debt higher (a TODO and a file over 500 lines added): deps fine + debt up is a miss"
  mk_bun; mk_q off advise; fresh_deps; debt 2 1
  stored 2026-10-08 debt=1
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 1
  expect_out "debt: 3 now — 2 TODO/FIXME/HACK/XXX marker(s), 1 source file(s) over 500 lines"
  expect_out "— up 2"
  expect_out "tech-debt-freshness: 0 package(s) behind + 2 debt item(s) added = 2"
  expect_out "tech-debt-freshness counts: debt=3 todo=2 large=1 behind=0"
  expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | 2 | 0 | fail"

t "trend: deps behind + debt down is a miss too: shrinking debt does not offset a package behind"
  mk_bun; mk_q off advise; debt 0 0
  dd npm left-pad 2.1.0; osv "$R/bun.lock" "$(pkg npm left-pad 1.0.0)"
  stored 2026-10-08 debt=4
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 1
  expect_out "— down 4"
  expect_out "tech-debt-freshness: 1 package(s) behind + 0 debt item(s) added = 1"
  expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | 1 | 0 | fail"

t "trend: the only stored reading is 10 days old: not covered, never a pass; the count is still printed"
  mk_bun; mk_q off advise; fresh_deps; debt 1 0
  stored 2026-10-29 debt=9
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 2
  expect_out "tech-debt-freshness counts: debt=1 todo=1 large=0 behind=0"
  expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | - | 0 | not covered — debt trend: no stored reading with a debt count from 30 or more days before 2026-11-08"

t "trend: exactly 30 days old is old enough (the boundary); 29 is not"
  mk_bun; mk_q off advise; fresh_deps; debt 1 0
  stored 2026-10-09 debt=1
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 0
  expect_out "debt: 1 on 2026-10-09 (run r2026-10-09), 30 day(s) before 2026-11-08 — unchanged"
  run_audit --quality "$Q" --as-of 2026-11-07 "$R"
  expect_exit 2
  expect_out "not covered — debt trend: no stored reading with a debt count from 30 or more days before 2026-11-07"

t "trend: no readings at all (no origin, no branch): not covered"
  mk_bun; mk_q off advise; fresh_deps
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 2
  expect_out "not covered — debt trend: no sparkle-readings branch (and no origin remote)"
  expect_out "tech-debt-freshness counts: debt=0 todo=0 large=0 behind=0"

t "trend: an origin with no sparkle-readings branch yet: not covered"
  mk_bun; mk_q off advise; fresh_deps
  o=$(mktemp -d "$TEST_TMP/origin.XXXXXX"); git init -q --bare "$o"; git -C "$R" remote add origin "$o"
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 2
  expect_out "not covered — debt trend: origin has no sparkle-readings branch yet"

t "trend: an origin that cannot be reached: not covered, never the local copy"
  mk_bun; mk_q off advise; fresh_deps
  git -C "$R" update-ref refs/heads/sparkle-readings HEAD
  git -C "$R" remote add origin "$TEST_TMP/no-such-origin"
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 2
  expect_out "not covered — debt trend: cannot reach origin to read sparkle-readings"

t "trend control: a newer reading inside the 30 days is not the one compared, nor an older one"
  mk_bun; mk_q off advise; fresh_deps; debt 2 0
  stored 2026-10-01 debt=9 2026-10-08 debt=2 2026-10-20 debt=0
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 0
  expect_out "debt: 2 on 2026-10-08 (run r2026-10-08), 31 day(s) before 2026-11-08 — unchanged"
  expect_no_out "2026-10-20 (run"
  expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | 0 | 0 | pass"

t "trend: a line with no debt count is passed over; a not covered night's count still serves"
  mk_bun; mk_q off advise; fresh_deps; debt 3 0
  R_LINE='tech-debt-freshness | advise | scripts/lib/deps-dev.sh | - | 0 | not covered — deps.dev could not be reached'
  f=$(mktemp "$TEST_TMP/rec.XXXXXX"); printf '%s\ntech-debt-freshness counts: debt=3 todo=3 large=0\n' "$R_LINE" > "$f"
  rec_line 2026-10-05 nc1 "$f"
  stored 2026-10-08 -
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 0
  expect_out "debt: 3 on 2026-10-05 (run nc1), 34 day(s) before 2026-11-08 — unchanged"

t "trend: a line on the branch that cannot be read: not covered, naming the line (local branch, no origin)"
  mk_bun; mk_q off advise; fresh_deps
  head_r=$(git -C "$R" rev-parse HEAD)
  blob=$(printf '2026-10-01\tr1\t%s\t%s\tdebt=07\n' "$head_r" "$TD_PASS" | git -C "$R" hash-object -w --stdin)
  tree=$(printf '100644 blob %s\ttech-debt-freshness.tsv\n' "$blob" | git -C "$R" mktree)
  tree=$(printf '040000 tree %s\treadings\n' "$tree" | git -C "$R" mktree)
  git -C "$R" update-ref refs/heads/sparkle-readings "$(git -C "$R" commit-tree "$tree" -m bad)"
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 2
  expect_out "not covered — debt trend: sparkle-readings:readings/tech-debt-freshness.tsv line 1 cannot be read: counts 'debt=07' are not"
  blob=$(printf '2026-10-01\tr1\t%s\t%s\tdebt=0\n' "$head_r" "$TD_PASS" | git -C "$R" hash-object -w --stdin)
  tree=$(printf '100644 blob %s\ttech-debt-freshness.tsv\n' "$blob" | git -C "$R" mktree)
  tree=$(printf '040000 tree %s\treadings\n' "$tree" | git -C "$R" mktree)
  git -C "$R" update-ref refs/heads/sparkle-readings "$(git -C "$R" commit-tree "$tree" -m good)"
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 0
  expect_out "debt: 0 on 2026-10-01 (run r1), 38 day(s) before 2026-11-08 — unchanged"

t "trend: no --as-of: not covered (no clock is read); the count is still printed"
  mk_bun; mk_q off advise; fresh_deps
  stored 2026-10-01 debt=0
  run_audit --quality "$Q" "$R"
  expect_exit 2
  expect_out "tech-debt-freshness counts: debt=0 todo=0 large=0 behind=0"
  expect_out "tech-debt-freshness | advise | scripts/lib/deps-dev.sh | - | 0 | not covered — debt trend: no --as-of date"

t "trend: both halves not covered name both reasons; a night OSV-Scanner fails still counts the debt"
  mk_bun; mk_q off advise; debt 1 0
  osv_raw ''
  OSV_RC=127 OSV_ERR="database down" run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  expect_exit 2
  expect_out "tech-debt-freshness counts: debt=1 todo=1 large=0"
  expect_no_out "behind="
  expect_out "not covered — osv-scanner exited 127: database down; debt trend: no sparkle-readings branch"

t "trend: a bad --as-of is a usage error"
  mk_bun; mk_q off advise
  run_audit --quality "$Q" --as-of 2026-02-30 "$R"
  expect_exit 2
  expect_out "--as-of '2026-02-30' is not a real date"

t "record round trip: the audit's output, recorded, stores the counts after the evidence line"
  mk_bun; mk_q off advise; fresh_deps; debt 2 0
  stored 2026-10-08 debt=5
  run_audit --quality "$Q" --as-of "$AS_OF" "$R"
  printf '%s\n' "$OUTPUT" > "$TEST_TMP/audit.out"
  OUTPUT=$(cd "$R" && bash "$REC" --date "$AS_OF" --run 9 --from "$TEST_TMP/audit.out" tech-debt-freshness 2>&1); STATUS=$?
  expect_exit 0
  git -C "$R" fetch -q origin
  OUTPUT=$(git -C "$R" show "origin/sparkle-readings:readings/tech-debt-freshness.tsv" 2>&1 | tail -n 1)
  expect_out "${TAB}tech-debt-freshness | advise | scripts/lib/deps-dev.sh | 0 | 0 | pass${TAB}debt=2 todo=2 large=0 behind=0"

# ---------------------------------------------------------------------------
# Usage
# ---------------------------------------------------------------------------

t "usage: an override flag is refused; a directory outside git is refused"
  run_audit --force "$TEST_TMP"
  expect_exit 2
  expect_out "there is no override"
  d=$(mktemp -d "$TEST_TMP/nogit.XXXXXX")
  run_audit "$d"
  expect_exit 2
  expect_out "not a git repository"

# ---------------------------------------------------------------------------
# What reacts to the two dimensions gaining a checker
# ---------------------------------------------------------------------------

t "registry: the two checkers are listed and the registry check passes"
  run_cmd bash "$REPO_ROOT/scripts/quality-registry-check.sh"
  expect_exit 0
  d=$(mktemp -d "$TEST_TMP/noq.XXXXXX")
  OUTPUT=$(cd "$d" && bash "$TOPO" --effective 2>&1)
  expect_out "supply-chain${TAB}off${TAB}default${TAB}0${TAB}scripts/dependency-audit.sh${TAB}off${TAB}nightly"
  expect_out "tech-debt-freshness${TAB}off${TAB}default${TAB}0${TAB}scripts/lib/deps-dev.sh,scripts/lib/debt-trend.sh${TAB}off${TAB}nightly"

t "scheduled: a dimension the registry schedules cannot be enforced while its readings have no home; advise can"
  mk_q enforce enforce
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "FAIL  scheduled "
  expect_out "supply-chain"
  expect_out "tech-debt-freshness"
  expect_no_out "FAIL  enforce "
  mk_q advise advise
  run_cmd bash "$TOPO" "$Q"
  expect_exit 0

t "scheduled: moving it to per-phase does not get round it (nothing reads it per phase)"
  Q=$(mktemp "$TEST_TMP/quality.XXXXXX")
  printf '# Q\n\n```yaml\ndimensions:\n  - id: supply-chain\n    mode: enforce\n    cadence: per-phase\n```\n' > "$Q"
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "FAIL  scheduled "
  expect_out "supply-chain"

t "scheduled control: a per-phase dimension a project moves to nightly may still be enforced"
  Q=$(mktemp "$TEST_TMP/quality.XXXXXX")
  printf '# Q\n\n```yaml\ndimensions:\n  - id: naming-glossary\n    mode: enforce\n    cadence: nightly\n```\n' > "$Q"
  run_cmd bash "$TOPO" "$Q"
  expect_exit 0

t "propose: neither is an entry (nightly), both listed as needing the nightly workflow"
  run_cmd bash "$TOPO" --propose dependencies
  expect_exit 0
  expect_no_out "id: supply-chain"
  expect_no_out "id: tech-debt-freshness"
  expect_out "  #   supply-chain — needs the nightly CI workflow"
  expect_out "  #   tech-debt-freshness — needs the nightly CI workflow"
