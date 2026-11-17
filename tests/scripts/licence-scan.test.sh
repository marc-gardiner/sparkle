#!/usr/bin/env bash
# Tests for licence-compliance (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md
# § Licence compliance, read from the SBOM): scripts/licence-scan.sh, the reading; scripts/quality-topology-check.sh's `allow-list` check and
# --standard, which check and hand it the allow-list; the general --propose rule ignite uses to
# recommend it (and every other dimension that can be checked); and its evidence line, which
# scripts/quality-evidence.sh reads by running the scan itself.
#
# Each scan case is a fresh repo R with `.sparkle/.local/` ignored, as /sparkle:ignite sets a
# project up, a quality.md Q outside it, and its SBOMs written where the verifier writes them
# (docs/quality-programme-design.md § Every ecosystem in the repo is read: one per folder that holds an ecosystem's manifest, one per project for .NET).

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SCAN="$REPO_ROOT/scripts/licence-scan.sh"
TOPO="$REPO_ROOT/scripts/quality-topology-check.sh"
QE="$REPO_ROOT/scripts/quality-evidence.sh"
SBOM_DIR=.sparkle/.local/licence
SBOM_REL=$SBOM_DIR/node.cdx.json

# mk_q <standard> [mode] -- Q, a quality.md enforcing licence-compliance with <standard>
# (no standard line when <standard> is empty).
mk_q() {
  Q=$(mktemp "$TEST_TMP/quality.XXXXXX")
  { printf '# Quality\n\n```yaml\ndimensions:\n  - id: licence-compliance\n    mode: %s\n' "${2:-enforce}"
    [ -z "$1" ] || printf '    standard: "%s"\n' "$1"
    printf '```\n'; } > "$Q"
}

# mk_r -- R, a repo with a committed package.json and .sparkle/.local/ ignored.
mk_r() {
  R=$(mk_repo)
  printf '.sparkle/.local/\n' > "$R/.gitignore"
  printf '{"name":"app"}\n' > "$R/package.json"
  git -C "$R" add -A && git -C "$R" commit -qm deps
}

# comp <name> <licenses-json> [version] [group] -- one CycloneDX component.
comp() {
  local g=""; [ -z "${4:-}" ] || g="\"group\":\"$4\","
  printf '{%s"name":"%s","version":"%s","licenses":%s}' "$g" "$1" "${3:-1.0.0}" "$2"
}
lid() { printf '[{"license":{"id":"%s"}}]' "$1"; }
lexpr() { printf '[{"expression":"%s"}]' "$1"; }

# sbom_at <name> <component>... -- writes R's SBOM <name> under the SBOM folder (node.cdx.json,
# node/e2e.cdx.json, dotnet/src/Api/Api.csproj.cdx.json), after the change it describes.
sbom_at() {
  local IFS=, f="$R/$SBOM_DIR/$1"
  shift
  mkdir -p "$(dirname "$f")"
  printf '{"bomFormat":"CycloneDX","specVersion":"1.6","metadata":{"component":{"name":"app","licenses":[{"license":{"id":"GPL-3.0-only"}}]}},"components":[%s]}\n' "$*" > "$f"
}
# sbom <component>... -- the Node SBOM of mk_r's repo.
sbom() { sbom_at node.cdx.json "$@"; }

change_deps() { printf '{"name":"app","dependencies":{"x":"1"}}\n' > "$R/package.json"; }

run_scan() { run_cmd bash "$SCAN" --quality "$Q" "$@" "$R"; }

# expect_last <line> -- the scan's last non-empty line is exactly <line> (expect_out matches a
# part, so the bare count line would pass a check for the count line with its list, docs/quality-programme-design.md § A full licence read names its ecosystems).
expect_last() {
  local got
  got=$(printf '%s\n' "$OUTPUT" | tr -d '\r' | grep . | tail -n 1)
  [ "$got" = "$1" ] && _ok || _no "last line" "want: $1
got:  $got"
}

ALLOW="allow-list: MIT, Apache-2.0"

# ---------------------------------------------------------------------------
# The scan
# ---------------------------------------------------------------------------

t "no dependency file changed: skipped, whatever the SBOM says"
  mk_r; mk_q "$ALLOW"
  printf 'x\n' > "$R/app.js"
  sbom "$(comp bad "$(lid GPL-3.0-only)")"
  run_scan
  expect_exit 0
  expect_out "licence: skipped — no dependency change"

t "every licence allowed: 0 violations, exit 0, and the project's own licence is not counted"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp a "$(lid MIT)")" "$(comp b "$(lid Apache-2.0)")"
  run_scan
  expect_exit 0
  expect_out "licence: 0 violation(s) among 2 component(s)"

t "a full read of one ecosystem names it on the count line (docs/quality-programme-design.md § A full licence read names its ecosystems)"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp a "$(lid MIT)")" "$(comp copyleft "$(lid GPL-3.0-only)")"
  run_scan
  expect_exit 1
  expect_last "licence: 1 violation(s) among 2 component(s) — read: node"

t "a licence not on the allow-list is a violation, exit 1"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp a "$(lid MIT)")" "$(comp copyleft "$(lid GPL-3.0-only)" 2.1.0)"
  run_scan
  expect_exit 1
  expect_out "violation: copyleft@2.1.0 — GPL-3.0-only is not on the allow-list"
  expect_out "licence: 1 violation(s) among 2 component(s)"

t "ids match case-insensitively"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp a "$(lid mit)")" "$(comp b "$(lexpr 'APACHE-2.0')")"
  run_scan
  expect_exit 0
  expect_out "licence: 0 violation(s)"

t "a component with no licence data is a violation (fail closed)"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp mystery '[]')" '{"name":"bare","version":"2"}'
  run_scan
  expect_exit 1
  expect_out "violation: mystery@1.0.0 — no licence data"
  expect_out "violation: bare@2 — no licence data"
  expect_out "licence: 2 violation(s) among 2 component(s)"

t "a licence entry with neither id, name nor expression is no licence data"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp odd '[{"license":{"url":"https://example.com"}}]')"
  run_scan
  expect_exit 1
  expect_out "violation: odd@1.0.0 — no licence data"

t "an exception clears a violation, by name, and says why"
  mk_r; mk_q "$ALLOW; except mystery — vendored, MIT text in the repo"; change_deps
  sbom "$(comp mystery '[]')" "$(comp a "$(lid MIT)")"
  run_scan
  expect_exit 0
  expect_out "excepted: mystery@1.0.0 — vendored, MIT text in the repo"
  expect_out "licence: 0 violation(s) among 2 component(s)"

t "an exception pinned to a version does not clear another version"
  mk_r; mk_q "$ALLOW; except copyleft@1.0.0 — legal approved"; change_deps
  sbom "$(comp copyleft "$(lid GPL-3.0-only)" 2.0.0)"
  run_scan
  expect_exit 1
  expect_out "violation: copyleft@2.0.0"

t "an exception names a scoped component as group/name@version"
  mk_r; mk_q "$ALLOW; except @acme/kit@3.1.0 — internal"; change_deps
  sbom "$(comp kit '[]' 3.1.0 @acme)"
  run_scan
  expect_exit 0
  expect_out "excepted: @acme/kit@3.1.0 — internal"

t "OR is allowed when either side is"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp dual "$(lexpr 'GPL-3.0-only OR MIT')")"
  run_scan
  expect_exit 0
  expect_out "licence: 0 violation(s)"

t "AND is allowed only when both sides are"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp both "$(lexpr 'MIT AND GPL-3.0-only')")" "$(comp ok "$(lexpr 'MIT AND Apache-2.0')")"
  run_scan
  expect_exit 1
  expect_out "violation: both@1.0.0 — MIT AND GPL-3.0-only is not on the allow-list"
  expect_out "licence: 1 violation(s) among 2 component(s)"

t "AND binds tighter than OR, and parentheses group"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp p1 "$(lexpr 'MIT OR GPL-3.0-only AND GPL-2.0-only')")" "$(comp p2 "$(lexpr '(MIT OR GPL-3.0-only) AND GPL-2.0-only')")"        "$(comp p3 "$(lexpr '(GPL-3.0-only OR MIT) AND Apache-2.0')")"
  run_scan
  expect_exit 1
  expect_no_out "violation: p1@"
  expect_out "violation: p2@1.0.0"
  expect_no_out "violation: p3@"

t "WITH is allowed when the allow-list holds the exception form, or the bare licence"
  mk_r; mk_q "allow-list: MIT, GPL-2.0-only WITH Classpath-exception-2.0"; change_deps
  sbom "$(comp cp "$(lexpr 'GPL-2.0-only WITH Classpath-exception-2.0')")" "$(comp w "$(lexpr 'MIT WITH Some-exception')")" \
       "$(comp g2 "$(lid GPL-2.0-only)")"
  run_scan
  expect_exit 1
  expect_no_out "violation: cp@"
  expect_no_out "violation: w@"
  expect_out "violation: g2@1.0.0 — GPL-2.0-only is not on the allow-list"

t "an expression that does not parse is a violation, lower-case operators included"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp e1 "$(lexpr 'MIT OR')")" "$(comp e2 "$(lexpr 'MIT or Apache-2.0')")" "$(comp e3 "$(lexpr '(MIT')")" "$(comp e4 "$(lexpr '(MIT X OR Apache-2.0')")"
  run_scan
  expect_exit 1
  expect_out "violation: e1@1.0.0 — 'MIT OR' is not a valid SPDX expression"
  expect_out "violation: e2@1.0.0 — 'MIT or Apache-2.0' is not a valid SPDX expression"
  expect_out "violation: e3@1.0.0 — '(MIT' is not a valid SPDX expression"
  expect_out "violation: e4@1.0.0 — '(MIT X OR Apache-2.0' is not a valid SPDX expression"

t "a licence given by name passes only when the name is an allowed id"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp n1 '[{"license":{"name":"MIT"}}]')" "$(comp n2 '[{"license":{"name":"Custom EULA"}}]')"
  run_scan
  expect_exit 1
  expect_no_out "violation: n1@"
  expect_out "violation: n2@1.0.0 — licence named 'Custom EULA', not an SPDX id on the allow-list"

t "several licence entries on one component must all be allowed"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp two '[{"license":{"id":"MIT"}},{"license":{"id":"GPL-3.0-only"}}]')"
  run_scan
  expect_exit 1
  expect_out "violation: two@1.0.0 — GPL-3.0-only is not on the allow-list"

t "nested components are dependencies too"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom '{"name":"outer","version":"1","licenses":[{"license":{"id":"MIT"}}],"components":[{"name":"inner","version":"2","licenses":[{"license":{"id":"GPL-3.0-only"}}]}]}'
  run_scan
  expect_exit 1
  expect_out "violation: inner@2"
  expect_out "among 2 component(s)"

t "a lockfile change, and a manifest in a subfolder, are dependency changes"
  mk_r; mk_q "$ALLOW"
  printf 'lock\n' > "$R/yarn.lock"
  sbom "$(comp a "$(lid MIT)")"
  run_scan
  expect_out "licence: 0 violation(s)"
  mk_r; mk_q "$ALLOW"
  mkdir -p "$R/svc"; printf '[package]\n' > "$R/svc/Cargo.toml"
  sbom "$(comp a "$(lid MIT)")"
  sbom_at rust/svc.cdx.json "$(comp b "$(lid MIT)")"
  run_scan
  expect_out "licence: 0 violation(s) among 2 component(s)"

t "a file named like a manifest but not in the table is not a dependency change"
  mk_r; mk_q "$ALLOW"
  printf '{}\n' > "$R/tsconfig.json"
  run_scan
  expect_out "licence: skipped — no dependency change"

# --- .NET (docs/quality-programme-design.md § .NET in the SBOM table) --------------------------------------
# The table's .NET names are patterns (`*.csproj`), matched against a file's own name.

t ".NET: a changed project file in a subfolder is a dependency change, and --needs-sbom names it"
  mk_r; mk_q "$ALLOW"
  mkdir -p "$R/src/Api"; printf '<Project Sdk="Microsoft.NET.Sdk" />\n' > "$R/src/Api/Api.csproj"
  run_scan --needs-sbom
  expect_out "sbom: needed — src/Api/Api.csproj changed"
  expect_out "build: dotnet src/Api/Api.csproj — $(git -C "$R" rev-parse --show-toplevel)/$SBOM_DIR/dotnet/src/Api/Api.csproj.cdx.json"
  sbom "$(comp left-pad "$(lid MIT)")"
  sbom_at dotnet/src/Api/Api.csproj.cdx.json "$(comp Newtonsoft.Json "$(lid MIT)" 13.0.3)"
  run_scan
  expect_out "licence: 0 violation(s) among 2 component(s)"

t ".NET: the lockfile, the central package files, a solution and the other project files are dependency changes"
  for f in packages.lock.json src/Api/packages.lock.json src/Web/packages.Web.lock.json \
           Directory.Packages.props Directory.Build.props Directory.Build.targets \
           App.sln App.slnx lib/Core.fsproj lib/Old.vbproj legacy/packages.config; do
    mk_r; mk_q "$ALLOW"
    mkdir -p "$(dirname "$R/$f")"; printf 'x\n' > "$R/$f"
    run_scan --needs-sbom
    expect_out "sbom: needed — $f changed"
  done

t ".NET: a file that only starts like a project file, or a build output, is not a dependency change"
  mk_r; mk_q "$ALLOW"
  mkdir -p "$R/src/Api/obj"
  printf 'x\n' > "$R/src/Api/Api.csproj.user"
  printf '{}\n' > "$R/src/Api/obj/project.assets.json"
  printf 'x\n' > "$R/src/Api/Program.cs"
  git -C "$R" add -A
  run_scan --needs-sbom
  expect_out "sbom: not needed — no dependency change"

t "Bun: a change to bun.lock is a dependency change, and the verifier is told to build its SBOM with cdxgen"
  mk_r; mk_q "$ALLOW"
  printf 'lock\n' > "$R/bun.lock"
  run_scan --needs-sbom
  expect_out "sbom: needed — bun.lock changed"
  expect_out "build: bun . — $(git -C "$R" rev-parse --show-toplevel)/$SBOM_DIR/bun.cdx.json"
  expect_no_out "cannot build"
  for f in bun.lockb web/bun.lock web/bun.lockb; do
    mk_r; mk_q "$ALLOW"
    mkdir -p "$(dirname "$R/$f")"; printf 'lock\n' > "$R/$f"
    run_scan --needs-sbom
    expect_out "sbom: needed — $f changed"
  done

t "Bun: bun.lockb, the binary lockfile, cannot be built (cdxgen does not parse it); the verifier is told so"
  mk_r; mk_q "$ALLOW"
  printf 'lock\n' > "$R/bun.lockb"
  run_scan --needs-sbom
  expect_out "sbom: needed — bun.lockb changed"
  expect_out "cannot build: bun-lockb: cdxgen does not parse Bun's binary lockfile (bun.lockb)"
  expect_no_out "build: bun "

t "Bun: a folder at or below a bun.lock is read from it, not with npm sbom, which reads node_modules; a folder with none above it still is"
  mk_r; mk_q "$ALLOW"
  printf 'lock\n' > "$R/bun.lock"
  mkdir -p "$R/packages/a"
  printf '{"name":"a"}\n' > "$R/packages/a/package.json"
  git -C "$R" add -A; git -C "$R" commit -qm bun
  run_cmd bash "$SCAN" --sources "$R"
  expect_exit 0
  expect_out "build: bun . — bun.cdx.json"
  expect_no_out "build: node"
  mk_r; mk_q "$ALLOW"
  mkdir -p "$R/web" "$R/other"
  printf '{"name":"w"}\n' > "$R/web/package.json"; printf 'lock\n' > "$R/web/bun.lock"
  printf '{"name":"o"}\n' > "$R/other/package.json"
  git -C "$R" add -A; git -C "$R" commit -qm bun
  run_cmd bash "$SCAN" --sources "$R"
  expect_out "build: node . — node.cdx.json"
  expect_out "build: node other — node/other.cdx.json"
  expect_out "build: bun web — bun/web.cdx.json"
  expect_no_out "build: node web"

t ".NET: the probe lists the solution and project files, each named by the table's Manifest column, so ignite detects the dependencies surface"
  R=$(mk_repo)
  # bin/ and obj/ sit four folders deep, inside the probe's -maxdepth 4, so only the prune leaves them out
  mkdir -p "$R/src/Api/bin" "$R/src/Api/obj" "$R/node_modules/pkg" "$R/tests/Api.Tests"
  printf 'x\n' > "$R/App.sln"
  printf '<Project />\n' > "$R/src/Api/Api.csproj"
  printf '<Project />\n' > "$R/tests/Api.Tests/Api.Tests.csproj"
  printf '<Project />\n' > "$R/Directory.Packages.props"
  printf '<Project />\n' > "$R/src/Api/bin/Copied.csproj"
  printf '<Project />\n' > "$R/src/Api/obj/Generated.csproj"
  printf '<Project />\n' > "$R/node_modules/pkg/Pkg.csproj"
  run_cmd bash -c 'cd "$1" && bash "$2"' _ "$R" "$PROBE"
  expect_out "manifest: App.sln"
  expect_out "manifest: Directory.Packages.props"
  expect_out "manifest: src/Api/Api.csproj"
  expect_out "manifest: tests/Api.Tests/Api.Tests.csproj"
  expect_no_out "Copied.csproj"
  expect_no_out "Generated.csproj"
  expect_no_out "Pkg.csproj"
  # shellcheck source=../../scripts/lib/licence.sh
  . "$REPO_ROOT/scripts/lib/licence.sh"
  licence_table_load "$REPO_ROOT/context/licence-sbom-tools.md"
  m_lines=$(printf '%s\n' "$OUTPUT" | tr -d '\r' | sed -n 's/^manifest: //p')
  unmatched=""
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    licence_matches "$m" "${LIC_MANIFESTS[@]}" || unmatched="$unmatched $m"
  done <<< "$m_lines"
  OUTPUT="unmatched:${unmatched:- none}"
  expect_out "unmatched: none"

# --- several ecosystems in one repo (docs/quality-programme-design.md § Every ecosystem in the repo is read) ----------------
# mk_rd -- R, mk_r's repo with a committed .NET project beside its package.json.
API=dotnet/src/Api/Api.csproj.cdx.json
mk_rd() {
  mk_r
  mkdir -p "$R/src/Api"; printf '<Project Sdk="Microsoft.NET.Sdk" />\n' > "$R/src/Api/Api.csproj"
  git -C "$R" add -A && git -C "$R" commit -qm dotnet
}

t ".NET + Node: a licence only the .NET SBOM lists is a violation; with both allowed, both are read and pass"
  mk_rd; mk_q "$ALLOW"; change_deps
  sbom "$(comp left-pad "$(lid MIT)")"
  sbom_at "$API" "$(comp Copyleft.Lib "$(lid GPL-3.0-only)" 2.0.0)"
  run_scan
  expect_exit 1
  expect_out "violation: Copyleft.Lib@2.0.0 — GPL-3.0-only is not on the allow-list"
  expect_out "read: dotnet — 1 violation(s) among 1 component(s), from 1 SBOM(s)"
  expect_out "read: node — 0 violation(s) among 1 component(s), from 1 SBOM(s)"
  expect_out "licence: 1 violation(s) among 2 component(s)"
  sbom_at "$API" "$(comp Newtonsoft.Json "$(lid MIT)")"
  run_scan
  expect_exit 0
  expect_out "licence: 0 violation(s) among 2 component(s)"

t "a full read of two ecosystems names both in the table's order, node before dotnet, whatever order the SBOMs were written"
  mk_rd; mk_q "$ALLOW"; change_deps
  sbom_at "$API" "$(comp Newtonsoft.Json "$(lid MIT)")"
  sbom "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 0
  expect_last "licence: 0 violation(s) among 2 component(s) — read: node, dotnet"

t ".NET + Node: a licence only the Node SBOM lists is a violation too, when only .NET changed"
  mk_rd; mk_q "$ALLOW"
  printf '<Project Sdk="Microsoft.NET.Sdk"><ItemGroup /></Project>\n' > "$R/src/Api/Api.csproj"
  sbom "$(comp copyleft "$(lid GPL-3.0-only)")"
  sbom_at "$API" "$(comp Newtonsoft.Json "$(lid MIT)")"
  run_scan
  expect_exit 1
  expect_out "violation: copyleft@1.0.0"

t "a missing SBOM for one ecosystem is named, the others are read, and the whole reading is not covered"
  mk_rd; mk_q "$ALLOW"; change_deps
  sbom "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — dotnet src/Api/Api.csproj: no SBOM at $SBOM_DIR/$API"
  expect_out "; read node: 0 violation(s) among 1 component(s)"

t "two ecosystems not read are both named, before what was read"
  mk_rd; mk_q "$ALLOW"; change_deps
  printf 'lock\n' > "$R/bun.lockb"
  sbom "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — bun-lockb: cdxgen does not parse Bun's binary lockfile (bun.lockb); dotnet src/Api/Api.csproj: no SBOM at $SBOM_DIR/$API; read node: 0 violation(s) among 1 component(s)"

t "a partial read with a violation is still not covered, and the violation is printed"
  mk_rd; mk_q "$ALLOW"; change_deps
  sbom "$(comp copyleft "$(lid GPL-3.0-only)")"
  run_scan
  expect_exit 2
  expect_out "violation: copyleft@1.0.0"
  expect_out "; read node: 1 violation(s) among 1 component(s)"

t "Bun's binary lockfile beside Node: bun-lockb is named not covered, whatever Node reads; without bun.lockb the same repo passes"
  mk_r; mk_q "$ALLOW"
  printf 'lock\n' > "$R/bun.lockb"
  sbom "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 2
  expect_last "licence: not covered — bun-lockb: cdxgen does not parse Bun's binary lockfile (bun.lockb); read node: 0 violation(s) among 1 component(s)"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 0

t "an SBOM of an ecosystem that did not change, built before the change, is stale; rebuilt, it is read"
  mk_rd; mk_q "$ALLOW"
  sbom_at "$API" "$(comp Newtonsoft.Json "$(lid MIT)")"
  touch -d '2001-01-01 00:00:00' "$R/$SBOM_DIR/$API"
  change_deps
  sbom "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — dotnet src/Api/Api.csproj: the SBOM at $SBOM_DIR/$API is older than package.json"
  sbom_at "$API" "$(comp Newtonsoft.Json "$(lid MIT)")"
  run_scan
  expect_exit 0

t "several solutions at the root: one SBOM per project, none picked, and a component in two counts once"
  mk_r; mk_q "$ALLOW"
  mkdir -p "$R/src/Api" "$R/src/Web"
  printf 'x\n' > "$R/App.sln"; printf 'x\n' > "$R/Tools.slnx"
  printf '<Project />\n' > "$R/src/Api/Api.csproj"; printf '<Project />\n' > "$R/src/Web/Web.fsproj"
  run_scan --needs-sbom
  expect_out "build: dotnet src/Api/Api.csproj — "
  expect_out "build: dotnet src/Web/Web.fsproj — "
  expect_no_out "several solution"
  expect_no_out "build: dotnet App.sln"
  sbom "$(comp left-pad "$(lid MIT)")"
  sbom_at "$API" "$(comp Shared "$(lid MIT)")"
  sbom_at dotnet/src/Web/Web.fsproj.cdx.json "$(comp Shared "$(lid MIT)")"
  run_scan
  expect_exit 0
  expect_out "read: dotnet — 0 violation(s) among 1 component(s), from 2 SBOM(s)"
  expect_out "licence: 0 violation(s) among 2 component(s)"
  sbom_at dotnet/src/Web/Web.fsproj.cdx.json "$(comp Other "$(lid MIT)")"
  run_scan
  expect_out "licence: 0 violation(s) among 3 component(s)"

t ".NET: a packages.config is its own SBOM; central package files alone give nothing to build from"
  mk_r; mk_q "$ALLOW"
  mkdir -p "$R/legacy"; printf '<packages />\n' > "$R/legacy/packages.config"
  run_scan --needs-sbom
  expect_out "build: dotnet legacy/packages.config — "
  mk_r; mk_q "$ALLOW"
  printf '<Project />\n' > "$R/Directory.Packages.props"
  run_scan --needs-sbom
  expect_out "cannot build: dotnet: no project file or packages.config to build an SBOM from"

# --- one ecosystem in several folders: one SBOM per folder (docs/quality-programme-design.md § Every ecosystem in the repo is read) ----------------------
# mk_rn -- R, a repo with two committed Node folders, web/ and e2e/, and no root manifest.
WEB=node/web.cdx.json E2E=node/e2e.cdx.json
mk_rn() {
  R=$(mk_repo)
  printf '.sparkle/.local/\n' > "$R/.gitignore"
  mkdir -p "$R/web" "$R/e2e"
  printf '{"name":"web"}\n' > "$R/web/package.json"; printf '{"name":"e2e"}\n' > "$R/e2e/package.json"
  git -C "$R" add -A && git -C "$R" commit -qm deps
}
# top -- R as git names it (the scan prints paths under it).
top() { git -C "$R" rev-parse --show-toplevel; }
# web_changed -- a dependency change in web/ only.
web_changed() { printf '{"name":"web","dependencies":{"x":"1"}}\n' > "$R/web/package.json"; }

t "two Node folders: one SBOM per folder, each at a path that mirrors it"
  mk_rn; mk_q "$ALLOW"; web_changed
  run_scan --needs-sbom
  expect_out "build: node e2e — $(top)/$SBOM_DIR/$E2E
build: node web — $(top)/$SBOM_DIR/$WEB"
  expect_no_out "cannot build"
  run_cmd bash "$SCAN" --sources "$R"
  expect_out "build: node e2e — $E2E
build: node web — $WEB"

t "two Node folders: a licence only one folder's SBOM lists breaks the allow-list; both allowed pass"
  mk_rn; mk_q "$ALLOW"; web_changed
  sbom_at "$WEB" "$(comp left-pad "$(lid MIT)")"
  sbom_at "$E2E" "$(comp copyleft "$(lid GPL-3.0-only)")"
  run_scan
  expect_exit 1
  expect_out "violation: copyleft@1.0.0 — GPL-3.0-only is not on the allow-list"
  expect_out "read: node — 1 violation(s) among 2 component(s), from 2 SBOM(s)"
  expect_out "licence: 1 violation(s) among 2 component(s)"
  sbom_at "$E2E" "$(comp playwright "$(lid Apache-2.0)")"
  run_scan
  expect_exit 0
  expect_out "licence: 0 violation(s) among 2 component(s)"

t "two Node folders: one folder's SBOM missing is named by its folder; built, the reading passes"
  mk_rn; mk_q "$ALLOW"; web_changed
  sbom_at "$WEB" "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — node e2e: no SBOM at $SBOM_DIR/$E2E; read node: 0 violation(s) among 1 component(s)"
  expect_no_out "node web:"
  sbom_at "$E2E" "$(comp playwright "$(lid Apache-2.0)")"
  run_scan
  expect_exit 0

t "two Node folders: a folder whose manifest did not change still needs a fresh SBOM, named by its folder"
  mk_rn; mk_q "$ALLOW"
  sbom_at "$WEB" "$(comp left-pad "$(lid MIT)")"
  touch -d '2001-01-01 00:00:00' "$R/$SBOM_DIR/$WEB"
  printf '{"name":"e2e","dependencies":{"x":"1"}}\n' > "$R/e2e/package.json"
  sbom_at "$E2E" "$(comp playwright "$(lid Apache-2.0)")"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — node web: the SBOM at $SBOM_DIR/$WEB is older than e2e/package.json"
  expect_no_out "node e2e:"
  sbom_at "$WEB" "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 0

t "two Node folders: an SBOM at the root's path is not read for either folder"
  mk_rn; mk_q "$ALLOW"; web_changed
  sbom "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — node e2e: no SBOM at $SBOM_DIR/$E2E; node web: no SBOM at $SBOM_DIR/$WEB"

t "a workspace root and its member: the root's SBOM listing the member's packages too counts each once"
  mk_r; mk_q "$ALLOW"
  printf '{"name":"app","workspaces":["packages/a"]}\n' > "$R/package.json"
  mkdir -p "$R/packages/a"; printf '{"name":"a","dependencies":{"x":"1"}}\n' > "$R/packages/a/package.json"
  run_scan --needs-sbom
  expect_out "build: node . — $(top)/$SBOM_DIR/node.cdx.json
build: node packages/a — $(top)/$SBOM_DIR/node/packages/a.cdx.json"
  sbom "$(comp left-pad "$(lid MIT)")" "$(comp x "$(lid MIT)")"
  sbom_at node/packages/a.cdx.json "$(comp x "$(lid MIT)")"
  run_scan
  expect_exit 0
  expect_out "read: node — 0 violation(s) among 2 component(s), from 2 SBOM(s)"
  sbom_at node/packages/a.cdx.json "$(comp y "$(lid MIT)")"
  run_scan
  expect_out "licence: 0 violation(s) among 3 component(s)"

t "Python at the root and in docs/: each folder its own SBOM, and docs/ alone can break the allow-list"
  R=$(mk_repo); mk_q "$ALLOW"
  printf '.sparkle/.local/\n' > "$R/.gitignore"
  mkdir -p "$R/docs"
  printf '[project]\nname = "app"\n' > "$R/pyproject.toml"; printf 'sphinx\n' > "$R/docs/requirements.txt"
  run_scan --needs-sbom
  expect_out "build: python . — $(top)/$SBOM_DIR/python.cdx.json
build: python docs — $(top)/$SBOM_DIR/python/docs.cdx.json"
  sbom_at python.cdx.json "$(comp requests "$(lid Apache-2.0)")"
  sbom_at python/docs.cdx.json "$(comp gpl-theme "$(lid GPL-3.0-only)")"
  run_scan
  expect_exit 1
  expect_out "violation: gpl-theme@1.0.0 — GPL-3.0-only is not on the allow-list"
  expect_out "read: python — 1 violation(s) among 2 component(s), from 2 SBOM(s)"
  sbom_at python/docs.cdx.json "$(comp sphinx "$(lid MIT)")"
  run_scan
  expect_exit 0
  rm "$R/$SBOM_DIR/python/docs.cdx.json"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — python docs: no SBOM at $SBOM_DIR/python/docs.cdx.json"

t "one subfolder: its SBOM is built there, at the path that mirrors it, not at the root's"
  R=$(mk_repo); mk_q "$ALLOW"
  printf '.sparkle/.local/\n' > "$R/.gitignore"
  mkdir -p "$R/web"; printf '{}\n' > "$R/web/package.json"; printf 'x\n' > "$R/web/yarn.lock"
  run_scan --needs-sbom
  expect_out "build: node web — $(top)/$SBOM_DIR/$WEB"
  sbom "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — node web: no SBOM at $SBOM_DIR/$WEB"
  sbom_at "$WEB" "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 0

t "a lockfile in a folder with no manifest builds nothing there, but its change still needs every SBOM rebuilt"
  mk_r; mk_q "$ALLOW"
  mkdir -p "$R/tools"; printf 'lock\n' > "$R/tools/yarn.lock"
  run_scan --needs-sbom
  expect_out "sbom: needed — tools/yarn.lock changed"
  expect_out "build: node . — "
  expect_no_out "build: node tools"
  sbom "$(comp left-pad "$(lid MIT)")"
  touch -d '2001-01-01 00:00:00' "$R/$SBOM_REL"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — node: the SBOM at $SBOM_REL is older than tools/yarn.lock"
  sbom "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 0

t "a deleted folder builds no SBOM, and one left over from it is not read; while it is there, it is"
  mk_rn; mk_q "$ALLOW"; web_changed
  sbom_at "$WEB" "$(comp left-pad "$(lid MIT)")"
  sbom_at "$E2E" "$(comp copyleft "$(lid GPL-3.0-only)")"
  run_scan
  expect_exit 1
  git -C "$R" rm -q e2e/package.json
  run_scan --needs-sbom
  expect_no_out "build: node e2e"
  sbom_at "$WEB" "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 0
  expect_out "licence: 0 violation(s) among 1 component(s)"

t "a lockfile with no manifest is named; a manifest beside it builds"
  R=$(mk_repo); mk_q "$ALLOW"
  printf '.sparkle/.local/\n' > "$R/.gitignore"
  printf 'x\n' > "$R/go.sum"
  run_scan --needs-sbom
  expect_out "cannot build: go: no manifest to build an SBOM from, only go.sum"
  printf 'module x\n' > "$R/go.mod"
  run_scan --needs-sbom
  expect_out "build: go . — "

t "an ignored or deleted dependency file is not an ecosystem in the repo"
  mk_r; mk_q "$ALLOW"
  printf 'vendor/\n' >> "$R/.gitignore"
  mkdir -p "$R/vendor/x"; printf '<Project />\n' > "$R/vendor/x/X.csproj"
  change_deps
  sbom "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 0
  mk_rd; mk_q "$ALLOW"; change_deps
  rm "$R/src/Api/Api.csproj"
  sbom "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 0
  expect_out "licence: 0 violation(s) among 1 component(s)"

t "every dependency file removed: nothing is left to read, not covered"
  mk_r; mk_q "$ALLOW"
  git -C "$R" rm -q package.json
  sbom "$(comp left-pad "$(lid MIT)")"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — no dependency file of any ecosystem is left in the repo"

t "--sources lists every SBOM by name, needs no quality.md and no change"
  mk_rd
  printf 'lock\n' > "$R/bun.lockb"; git -C "$R" add -A; git -C "$R" commit -qm bun
  run_cmd bash "$SCAN" --sources "$R"
  expect_exit 0
  expect_out "build: node . — node.cdx.json
build: dotnet src/Api/Api.csproj — dotnet/src/Api/Api.csproj.cdx.json
cannot build: bun-lockb: cdxgen does not parse Bun's binary lockfile (bun.lockb)"

t "the table: a row with no ecosystem id is refused, and the binary lockfile's reason is read from its Tool column"
  T2="$TEST_TMP/licence-tools-$RANDOM.md"
  sed 's/| Node (`node`) |/| Node |/' "$REPO_ROOT/context/licence-sbom-tools.md" > "$T2"
  OUTPUT=$(bash -c '. "$1"; licence_table_load "$2" && echo loaded || echo "refused: $LIC_ERR"' _ "$REPO_ROOT/scripts/lib/licence.sh" "$T2" 2>&1)
  expect_out "refused: $T2: a row of the '| Manifest | Lockfiles |' table names no ecosystem id"
  OUTPUT=$(bash -c '. "$1"; licence_table_load "$2" || exit 1; for i in "${!LIC_ECOS[@]}"; do printf "%s=%s\n" "${LIC_ECOS[i]}" "${LIC_ECO_NC[i]}"; done' _ "$REPO_ROOT/scripts/lib/licence.sh" "$REPO_ROOT/context/licence-sbom-tools.md" 2>&1)
  expect_out "node=
python="
  expect_out "dotnet=
bun=
bun-lockb=cdxgen does not parse Bun's binary lockfile"

# --- Bun: cdxgen's SBOM of bun.lock (docs/quality-programme-design.md § Bun is read) --------------
# tests/fixtures/bun-cdxgen/bom.cdx.json is what `@cyclonedx/cdxgen@12.9.1 -t bun --spec-version 1.6`
# printed for that folder's package.json and bun.lock (FETCH_LICENSE=true, a folder with no
# node_modules), recorded once; its only edit is the path in its SrcFile properties. These cases
# never run cdxgen and never touch the network.
BUNFX="$REPO_ROOT/tests/fixtures/bun-cdxgen"

# mk_bun -- R, a repo whose package.json and bun.lock are the fixture's, committed, with a
# dependency change pending (bun.lock rewritten) and the recorded SBOM where the verifier writes it.
mk_bun() {
  R=$(mk_repo)
  printf '.sparkle/.local/\n' > "$R/.gitignore"
  cp "$BUNFX/package.json" "$BUNFX/bun.lock" "$R/"
  git -C "$R" add -A && git -C "$R" commit -qm deps
  printf '\n' >> "$R/bun.lock"
  mkdir -p "$R/$SBOM_DIR"
  cp "$BUNFX/bom.cdx.json" "$R/$SBOM_DIR/bun.cdx.json"
}

t "Bun: the table's Bun row runs a pinned cdxgen (an exact version) with licences fetched and the bun type named"
  OUTPUT=$(grep -a '^| `bun.lock` |' "$REPO_ROOT/context/licence-sbom-tools.md" | tr -d '\r')
  expect_out "FETCH_LICENSE=true npx --yes @cyclonedx/cdxgen@"
  expect_out " -t bun "
  printf '%s\n' "$OUTPUT" | grep -qE 'cdxgen@[0-9]+\.[0-9]+\.[0-9]+ ' && _ok || _no "an exact cdxgen version" "$OUTPUT"

t "Bun: cdxgen's recorded SBOM is read; every locked package is a component, the nested one too, and a licence off the allow-list is named"
  mk_bun; mk_q "$ALLOW"
  run_scan
  expect_exit 1
  expect_out "violation: left-pad@1.3.0 — WTFPL is not on the allow-list"
  expect_out "read: bun — 1 violation(s) among 5 component(s), from 1 SBOM(s)"
  expect_last "licence: 1 violation(s) among 5 component(s) — read: bun"

t "Bun: the recorded SBOM lists exactly the packages bun.lock locks, at its locked versions (the fixture is what the test says it is)"
  want=$(grep -a -oE '^    "[^"]+": \["[^"]+"' "$BUNFX/bun.lock" | sed -E 's/^    "[^"]+": \["//; s/"$//' | LC_ALL=C sort)
  got=$(jq -r '.components[] | .name + "@" + .version' "$BUNFX/bom.cdx.json" | tr -d '\r' | LC_ALL=C sort)
  [ "$got" = "$want" ] && _ok || _no "SBOM components = bun.lock packages" "lock: $want
sbom: $got"
  [ "$(jq -r '[.components[] | select((.purl // "") == "")] | length' "$BUNFX/bom.cdx.json")" = 0 ] && _ok || _no "every component has a purl" ""

t "Bun: allowing the licence clears it; the same SBOM with WTFPL allowed is a pass"
  mk_bun; mk_q "$ALLOW, WTFPL"
  run_scan
  expect_exit 0
  expect_last "licence: 0 violation(s) among 5 component(s) — read: bun"

t "Bun: an SBOM cdxgen built without FETCH_LICENSE carries no licences, and every component is a violation (fail closed)"
  mk_bun; mk_q "$ALLOW, WTFPL"
  jq 'del(.components[].licenses)' "$BUNFX/bom.cdx.json" > "$R/$SBOM_DIR/bun.cdx.json"
  run_scan
  expect_exit 1
  expect_out "violation: chalk@5.3.0 — no licence data"
  expect_last "licence: 5 violation(s) among 5 component(s) — read: bun"

t "Bun: the SBOM is missing, so the reading is not covered, and the folder's package.json is not asked for a Node SBOM instead"
  mk_bun; mk_q "$ALLOW"
  rm "$R/$SBOM_DIR/bun.cdx.json"
  run_scan
  expect_exit 2
  expect_last "licence: not covered — bun: no SBOM at $SBOM_DIR/bun.cdx.json"

t "Bun: an SBOM built before the lockfile changed is stale"
  mk_bun; mk_q "$ALLOW"
  touch -d '2000-01-01' "$R/$SBOM_DIR/bun.cdx.json"
  run_scan
  expect_exit 2
  expect_out "bun: the SBOM at $SBOM_DIR/bun.cdx.json is older than bun.lock, so it was not built after the change"

# --- not covered: never a pass ---------------------------------------------------------

t "no SBOM after a dependency change is not covered, exit 2"
  mk_r; mk_q "$ALLOW"; change_deps
  run_scan
  expect_exit 2
  expect_out "licence: not covered — node: no SBOM at $SBOM_REL"

t "an SBOM older than the changed manifest is not covered"
  mk_r; mk_q "$ALLOW"
  sbom "$(comp a "$(lid MIT)")"
  touch -d '2001-01-01 00:00:00' "$R/$SBOM_REL"
  change_deps
  run_scan
  expect_exit 2
  expect_out "licence: not covered — node: the SBOM at $SBOM_REL is older than package.json"

t "a file that is not a CycloneDX SBOM is not covered"
  mk_r; mk_q "$ALLOW"; change_deps
  mkdir -p "$R/$SBOM_DIR"; printf '{"spdxVersion":"SPDX-2.3"}\n' > "$R/$SBOM_REL"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — node: $SBOM_REL is not a CycloneDX JSON SBOM"

t "an SBOM with no components is not covered: nothing was read"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom
  run_scan
  expect_exit 2
  expect_out "licence: not covered — node: no component in its SBOM(s), so nothing was read"

t "an allow-list that names no licence is not covered, not a pass"
  mk_r; mk_q "allow-list:" off; change_deps
  sbom "$(comp a "$(lid MIT)")"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — licence-compliance's standard is not a usable allow-list: the allow-list names no licence"

t "a quality.md that fails its check is not covered"
  mk_r; change_deps
  mk_q "allow-list: Apache 2.0"
  sbom "$(comp a "$(lid MIT)")"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — the project's quality.md fails scripts/quality-topology-check.sh"

t "no jq is not covered"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom "$(comp a "$(lid MIT)")"
  jqdir=$(bin_dir_of jq) dirs=""
  for c in bash git awk sed sort tr grep head tail mktemp dirname cat; do
    d=$(bin_dir_of "$c"); case ":$dirs:" in *":$d:"*) ;; *) dirs="$dirs${dirs:+:}$d" ;; esac
  done
  case ":$dirs:" in
    *":$jqdir:"*) printf 'skip  no jq: jq sits beside bash and git here (%s), so it cannot be left off PATH\n' "$jqdir" ;;
    *)
      OUTPUT=$(PATH="$dirs" bash "$SCAN" --quality "$Q" "$R" 2>&1); STATUS=$?
      expect_exit 2
      expect_out "licence: not covered — jq not found" ;;
  esac

# --- usage and --needs-sbom ------------------------------------------------------------

t "usage: an override flag is refused, and a directory outside git"
  mk_q "$ALLOW"
  run_cmd bash "$SCAN" --force "$TEST_TMP"
  expect_exit 2
  expect_out "there is no override"
  d=$(mktemp -d "$TEST_TMP/nogit.XXXXXX")
  run_cmd bash "$SCAN" "$d"
  expect_exit 2
  expect_out "not a git repository"

t "needs-sbom: licence-compliance on and a dependency change asks for the SBOM at its path"
  mk_r; mk_q "$ALLOW"; change_deps
  run_scan --needs-sbom
  expect_exit 0
  expect_out "sbom: needed — package.json changed; build every SBOM below"
  expect_out "build: node . — $(git -C "$R" rev-parse --show-toplevel)/$SBOM_REL"

t "needs-sbom: no dependency change needs none"
  mk_r; mk_q "$ALLOW"
  run_scan --needs-sbom
  expect_exit 0
  expect_out "sbom: not needed — no dependency change"

t "needs-sbom: licence-compliance off (the default) needs none, even after a dependency change"
  mk_r; change_deps
  Q=$(mktemp "$TEST_TMP/quality.XXXXXX"); printf 'dimensions: []\n' > "$Q"
  run_scan --needs-sbom
  expect_exit 0
  expect_out "sbom: not needed — licence-compliance is off"

# ---------------------------------------------------------------------------
# the `allow-list` check and --standard (scripts/quality-topology-check.sh)
# ---------------------------------------------------------------------------

t "allow-list: enforce with no standard fails: the registry's default is the empty allow-list"
  mk_q ""
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "allow-list licence-compliance: the allow-list names no licence"

t "allow-list: advise with an empty allow-list fails too"
  mk_q "allow-list:" advise
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "allow-list "

t "allow-list: off is not checked: an empty allow-list there passes"
  mk_q "allow-list:" off
  run_cmd bash "$TOPO" "$Q"
  expect_exit 0

t "allow-list: a filled allow-list with an exception passes"
  mk_q "allow-list: MIT, Apache-2.0, LicenseRef-acme, GPL-2.0-or-later, GPL-2.0-only WITH Classpath-exception-2.0; except left-pad@1.3.0 — vendored"
  run_cmd bash "$TOPO" "$Q"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "allow-list: an id that is not an SPDX id, NOASSERTION, a bad exception and a non-allow-list all fail"
  mk_q "allow-list: Apache 2.0, NOASSERTION; except left-pad; skip x — y"
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "'Apache 2.0' is not an SPDX licence id"
  expect_out "'NOASSERTION' is not a licence"
  expect_out "'except left-pad' — an exception is written 'except <package> — <reason>'"
  expect_out "'skip x — y' — an exception is written"
  mk_q "MIT, Apache-2.0"
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "standard 'MIT, Apache-2.0' is not an allow-list"

t "--standard prints the file's standard, or the registry's when the file names none"
  mk_q "$ALLOW"
  run_cmd bash "$TOPO" --standard licence-compliance "$Q"
  expect_exit 0
  [ "$OUTPUT" = "$ALLOW" ] && _ok || _no "the file's standard" "$OUTPUT"
  d=$(mktemp -d "$TEST_TMP/nostd.XXXXXX")
  OUTPUT=$(cd "$d" && bash "$TOPO" --standard licence-compliance 2>&1); STATUS=$?
  expect_exit 0
  [ "$OUTPUT" = "allow-list:" ] && _ok || _no "the registry's default" "$OUTPUT"

t "--standard on a failing file prints no standard, and refuses an unknown id or a second question"
  mk_q "allow-list:"
  run_cmd bash "$TOPO" --standard licence-compliance "$Q"
  expect_exit 1
  expect_no_out "allow-list:
"
  run_cmd bash "$TOPO" --standard licence "$Q"
  expect_exit 2
  run_cmd bash "$TOPO" --standard licence-compliance --effective "$Q"
  expect_exit 2

# ---------------------------------------------------------------------------
# --propose: ignite recommends what can be checked (docs/quality-programme-design.md § Licence compliance, read from the SBOM)
# ---------------------------------------------------------------------------

t "propose: an always dimension fits with no surface at all; with a checker but no target it is only counted"
  run_cmd bash "$TOPO" --propose ""
  expect_exit 0
  expect_no_out "id: technique-breadth"
  expect_no_out "technique-breadth"
  expect_out "# Sparkle cannot check "

t "propose: a dimension read only in CI (accessibility, per-pr) is listed as needing a browser run, with its surface"
  run_cmd bash "$TOPO" --propose ui
  expect_exit 0
  expect_no_out "id: accessibility"
  expect_out "  #   accessibility — needs a /sparkle:verify browser run"
  run_cmd bash "$TOPO" --propose ""
  expect_no_out "accessibility"

t "propose: dependencies lists licence-compliance as needing an allow-list; given one, recommends it"
  run_cmd bash "$TOPO" --propose dependencies
  expect_exit 0
  expect_no_out "id: licence-compliance"
  expect_out "  #   licence-compliance — needs an allow-list of the licences the project accepts first"
  run_cmd bash "$TOPO" --propose dependencies --allow-list MIT
  expect_out "  # licence-compliance: recommended, because the dependencies surface was detected
  - id: licence-compliance
    mode: advise
    standard: \"allow-list: MIT\""
  run_cmd bash "$TOPO" --propose ui
  expect_no_out "id: licence-compliance"

t "propose: an entry written with a blank allow-list is caught by allow-list; filled, it passes"
  P="$TEST_TMP/proposed-$RANDOM.md"
  printf 'dimensions:\n  - id: licence-compliance\n    mode: advise\n    standard: "allow-list:"\n' > "$P"
  run_cmd bash "$TOPO" "$P"
  expect_exit 1
  expect_out "allow-list licence-compliance"
  sed -i 's/standard: "allow-list:"/standard: "allow-list: MIT"/' "$P"
  run_cmd bash "$TOPO" "$P"
  expect_exit 0

t "propose: one that fits and has a checker but needs setup is listed with its need; one with no checker is only counted"
  run_cmd bash "$TOPO" --propose ""
  expect_out "  # Needs setup first: these fit this project and Sparkle can check each"
  expect_out "  #   supply-chain — needs the nightly CI workflow"
  expect_out "  # Sparkle cannot check "
  expect_no_out "id: supply-chain"

t "propose: a covered dimension keeps its bucket: licence-compliance still needs its allow-list, with the config as a hint"
  run_cmd bash "$TOPO" --propose dependencies --covered licence-compliance=.licensee.json,technique-breadth=x.cfg
  expect_exit 0
  expect_no_out "id: licence-compliance"
  expect_no_out "id: technique-breadth"
  expect_out "#   licence-compliance — needs an allow-list of the licences the project accepts first"
  expect_out "(found outside Sparkle: .licensee.json; a config file is not a reading)"
  expect_out "#   licence-compliance — covered outside Sparkle by .licensee.json"

t "propose: a dimension on by default is never re-proposed, enforce or advise"
  run_cmd bash "$TOPO" --propose ui,api,llm,data-store,dependencies
  expect_no_out "id: code-security"
  expect_no_out "id: code-smells"
  expect_no_out "id: readability-complexity"
  expect_no_out "#   code-smells"

t "propose: --covered alone recommends nothing"
  run_cmd bash "$TOPO" --covered supply-chain=renovate.json
  expect_exit 0
  expect_no_out "  - id:"
  expect_no_out "Needs setup first"
  expect_no_out "Sparkle cannot check"

# ---------------------------------------------------------------------------
# The evidence line (scripts/quality-evidence.sh runs the scan itself)
# ---------------------------------------------------------------------------

# mk_task -- T, a task that drops spec in R with a clean `phase: -` block.
mk_task() {
  mkdir -p "$R/.sparkle/tasks"
  T="$R/.sparkle/tasks/l.md"
  printf -- '---\nslug: l\n---\n# Task: l\n\n## Trust Ledger\n\n```yaml\n- phase: -\n' > "$T"
  printf -- '  verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n' >> "$T"
  printf -- '  standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: n/a, llm_security: n/a}\n' >> "$T"
  printf -- '  adversarial: CLEAN {guard: pass}\n  phase_gate: {verdict: n/a — spec dropped}\n```\n\n## Notes\n\nafter\n' >> "$T"
}
run_qe() {
  OUTPUT=$(cd "$R" && bash "$QE" --quality "$Q" "$T" - 2>&1); STATUS=$?
  LC=$(grep 'licence-compliance |' "$T" | tr -d '\r')
}
expect_lc() {
  [ "$LC" = "$1" ] && _ok || _no "licence-compliance line" "want: $1
got:  $LC
$OUTPUT"
}

t "evidence: a violation is the count, and fails against 0"
  mk_r; mk_q "$ALLOW"; change_deps; mk_task
  sbom "$(comp copyleft "$(lid GPL-3.0-only)")"
  run_qe
  expect_exit 0
  expect_lc '    - licence-compliance | enforce | scripts/licence-scan.sh — read: node | 1 | 0 | fail'

t "evidence: no violation passes"
  mk_r; mk_q "$ALLOW"; change_deps; mk_task
  sbom "$(comp a "$(lid MIT)")"
  run_qe
  expect_lc '    - licence-compliance | enforce | scripts/licence-scan.sh — read: node | 0 | 0 | pass'

t "evidence: no dependency change is skipped"
  mk_r; mk_q "$ALLOW"; mk_task
  run_qe
  expect_lc '    - licence-compliance | enforce | scripts/licence-scan.sh | - | 0 | skipped — no dependency change'

t "evidence: a missing SBOM is not covered, and the lines are still written"
  mk_r; mk_q "$ALLOW"; change_deps; mk_task
  run_qe
  expect_exit 0
  case "$LC" in
    "    - licence-compliance | enforce | scripts/licence-scan.sh | - | 0 | not covered — node: no SBOM at $SBOM_REL"*) _ok ;;
    *) _no "not covered" "$LC" ;;
  esac

t "evidence: advise reads the count too, and never blocks"
  mk_r; mk_q "$ALLOW" advise; change_deps; mk_task
  sbom "$(comp copyleft "$(lid GPL-3.0-only)")"
  run_qe
  expect_lc '    - licence-compliance | advise | scripts/licence-scan.sh — read: node | 1 | 0 | fail'

t "evidence: off by default, an unmodified project gets no licence line"
  mk_r; change_deps; mk_task
  Q=$(mktemp "$TEST_TMP/quality.XXXXXX"); printf 'dimensions: []\n' > "$Q"
  sbom "$(comp copyleft "$(lid GPL-3.0-only)")"
  run_qe
  expect_exit 0
  [ -z "$LC" ] && _ok || _no "no licence-compliance line" "$LC"

t "evidence: Bun's binary lockfile beside Node names it and what was read"
  mk_r; mk_q "$ALLOW"; mk_task
  printf 'lock\n' > "$R/bun.lockb"
  sbom "$(comp left-pad "$(lid MIT)")"
  run_qe
  expect_exit 0
  expect_lc "    - licence-compliance | enforce | scripts/licence-scan.sh | - | 0 | not covered — bun-lockb: cdxgen does not parse Bun's binary lockfile (bun.lockb); read node: 0 violation(s) among 1 component(s)"

t "evidence: a full read of two ecosystems carries both on the checker field, and --render reads the line (docs/quality-programme-design.md § A full licence read names its ecosystems)"
  mk_rd; mk_q "$ALLOW"; change_deps; mk_task
  sbom "$(comp left-pad "$(lid MIT)")"
  sbom_at "$API" "$(comp Newtonsoft.Json "$(lid MIT)")"
  run_qe
  expect_exit 0
  expect_lc '    - licence-compliance | enforce | scripts/licence-scan.sh — read: node, dotnet | 0 | 0 | pass'
  run_cmd bash "$QE" --render "$T"
  expect_exit 0
  expect_out '  - `licence-compliance` (enforce) — scripts/licence-scan.sh — read: node, dotnet — 0 vs 0: pass'

# A copy of scripts/ and context/ whose licence-scan.sh is a stub, in TEST_TMP, outside every R:
# the count lines a real scan never prints, which must not read as a pass.
LSTUB="$TEST_TMP/lsstub"
mkdir -p "$LSTUB"
cp -R "$REPO_ROOT/scripts" "$REPO_ROOT/context" "$LSTUB/"
stub_ls() { printf '#!/usr/bin/env bash\necho %q\n' "$1" > "$LSTUB/scripts/licence-scan.sh"; }
run_qe_stub() {
  OUTPUT=$(cd "$R" && bash "$LSTUB/scripts/quality-evidence.sh" --quality "$Q" "$T" - 2>&1); STATUS=$?
  LC=$(grep 'licence-compliance |' "$T" | tr -d '\r')
}

t "evidence control: the stub tree reads a well-formed full-read line as a pass, with its list"
  stub_ls 'licence: 0 violation(s) among 2 component(s) — read: node, dotnet'
  mk_r; mk_q "$ALLOW"; change_deps; mk_task
  run_qe_stub
  expect_exit 0
  expect_lc '    - licence-compliance | enforce | scripts/licence-scan.sh — read: node, dotnet | 0 | 0 | pass'

t "evidence: the bare count line, with no ecosystem list, is not covered, never a pass"
  stub_ls 'licence: 0 violation(s) among 2 component(s)'
  mk_r; mk_q "$ALLOW"; change_deps; mk_task
  run_qe_stub
  expect_exit 0
  expect_lc '    - licence-compliance | enforce | scripts/licence-scan.sh | - | 0 | not covered — scripts/licence-scan.sh could not run (exit 0): licence: 0 violation(s) among 2 component(s)'

t "evidence: a malformed ecosystem list is not covered, never a pass"
  mk_r; mk_q "$ALLOW"; change_deps
  for bad in 'licence: 0 violation(s) among 2 component(s) — read: ' \
             'licence: 0 violation(s) among 2 component(s) — read: node,dotnet' \
             'licence: 0 violation(s) among 2 component(s) — read: node, ' \
             'licence: 0 violation(s) among 2 component(s) — read: node dotnet'; do
    stub_ls "$bad"
    mk_task
    run_qe_stub
    expect_lc "    - licence-compliance | enforce | scripts/licence-scan.sh | - | 0 | not covered — scripts/licence-scan.sh could not run (exit 0): $bad"
  done
