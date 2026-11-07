#!/usr/bin/env bash
# Tests for licence-compliance (ROADMAP.md Phase 87 Wave 3a; docs/quality-programme-design.md
# § 31): scripts/licence-scan.sh, the reading; scripts/quality-topology-check.sh's QT9 and
# --standard, which check and hand it the allow-list; the general --propose rule ignite uses to
# recommend it (and every other dimension that can be checked); and its evidence line, which
# scripts/quality-evidence.sh reads by running the scan itself.
#
# Each scan case is a fresh repo R with `.sparkle/.local/` ignored, as /sparkle:ignite sets a
# project up, a quality.md Q outside it, and an SBOM written where the verifier writes it.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
SCAN="$REPO_ROOT/scripts/licence-scan.sh"
TOPO="$REPO_ROOT/scripts/quality-topology-check.sh"
QE="$REPO_ROOT/scripts/quality-evidence.sh"
SBOM_REL=.sparkle/.local/licence/sbom.cdx.json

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

# sbom <component>... -- writes R's SBOM, after the change it describes.
sbom() {
  local IFS=,
  mkdir -p "$R/.sparkle/.local/licence"
  printf '{"bomFormat":"CycloneDX","specVersion":"1.6","metadata":{"component":{"name":"app","licenses":[{"license":{"id":"GPL-3.0-only"}}]}},"components":[%s]}\n' "$*" > "$R/$SBOM_REL"
}

change_deps() { printf '{"name":"app","dependencies":{"x":"1"}}\n' > "$R/package.json"; }

run_scan() { run_cmd bash "$SCAN" --quality "$Q" "$@" "$R"; }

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
  run_scan
  expect_out "licence: 0 violation(s)"

t "a file named like a manifest but not in the table is not a dependency change"
  mk_r; mk_q "$ALLOW"
  printf '{}\n' > "$R/tsconfig.json"
  run_scan
  expect_out "licence: skipped — no dependency change"

# --- .NET (docs/quality-programme-design.md § 41) --------------------------------------
# The table's .NET names are patterns (`*.csproj`), matched against a file's own name.

t ".NET: a changed project file in a subfolder is a dependency change, and --needs-sbom names it"
  mk_r; mk_q "$ALLOW"
  mkdir -p "$R/src/Api"; printf '<Project Sdk="Microsoft.NET.Sdk" />\n' > "$R/src/Api/Api.csproj"
  run_scan --needs-sbom
  expect_out "sbom: needed — src/Api/Api.csproj changed"
  sbom "$(comp Newtonsoft.Json "$(lid MIT)" 13.0.3)"
  run_scan
  expect_out "licence: 0 violation(s) among 1 component(s)"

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

t "Bun is not covered: a change to bun.lock alone is not a dependency change"
  mk_r; mk_q "$ALLOW"
  printf 'lock\n' > "$R/bun.lock"
  run_scan --needs-sbom
  expect_out "sbom: not needed — no dependency change"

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
  licence_table_load "$REPO_ROOT/context/ignite/sbom-init.md"
  m_lines=$(printf '%s\n' "$OUTPUT" | tr -d '\r' | sed -n 's/^manifest: //p')
  unmatched=""
  while IFS= read -r m; do
    [ -n "$m" ] || continue
    licence_matches "$m" "${LIC_MANIFESTS[@]}" || unmatched="$unmatched $m"
  done <<< "$m_lines"
  OUTPUT="unmatched:${unmatched:- none}"
  expect_out "unmatched: none"

# --- not covered: never a pass ---------------------------------------------------------

t "no SBOM after a dependency change is not covered, exit 2"
  mk_r; mk_q "$ALLOW"; change_deps
  run_scan
  expect_exit 2
  expect_out "licence: not covered — no SBOM at $SBOM_REL"

t "an SBOM older than the changed manifest is not covered"
  mk_r; mk_q "$ALLOW"
  sbom "$(comp a "$(lid MIT)")"
  touch -d '2001-01-01 00:00:00' "$R/$SBOM_REL"
  change_deps
  run_scan
  expect_exit 2
  expect_out "licence: not covered — the SBOM at $SBOM_REL is older than package.json"

t "a file that is not a CycloneDX SBOM is not covered"
  mk_r; mk_q "$ALLOW"; change_deps
  mkdir -p "$R/.sparkle/.local/licence"; printf '{"spdxVersion":"SPDX-2.3"}\n' > "$R/$SBOM_REL"
  run_scan
  expect_exit 2
  expect_out "licence: not covered — $SBOM_REL is not a CycloneDX JSON SBOM"

t "an SBOM with no components is not covered: nothing was read"
  mk_r; mk_q "$ALLOW"; change_deps
  sbom
  run_scan
  expect_exit 2
  expect_out "licence: not covered — $SBOM_REL lists no components"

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
  expect_out "sbom: needed — package.json changed; write a CycloneDX JSON SBOM to $(git -C "$R" rev-parse --show-toplevel)/$SBOM_REL"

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
# QT9 and --standard (scripts/quality-topology-check.sh)
# ---------------------------------------------------------------------------

t "QT9: enforce with no standard fails: the registry's default is the empty allow-list"
  mk_q ""
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "QT9 allow-list licence-compliance: the allow-list names no licence"

t "QT9: advise with an empty allow-list fails too"
  mk_q "allow-list:" advise
  run_cmd bash "$TOPO" "$Q"
  expect_exit 1
  expect_out "QT9 allow-list"

t "QT9: off is not checked: an empty allow-list there passes"
  mk_q "allow-list:" off
  run_cmd bash "$TOPO" "$Q"
  expect_exit 0

t "QT9: a filled allow-list with an exception passes"
  mk_q "allow-list: MIT, Apache-2.0, LicenseRef-acme, GPL-2.0-or-later, GPL-2.0-only WITH Classpath-exception-2.0; except left-pad@1.3.0 — vendored"
  run_cmd bash "$TOPO" "$Q"
  expect_exit 0
  expect_out "VERDICT: PASS"

t "QT9: an id that is not an SPDX id, NOASSERTION, a bad exception and a non-allow-list all fail"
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
# --propose: ignite recommends what can be checked (§ 31)
# ---------------------------------------------------------------------------

t "propose: an always dimension fits with no surface at all; with a checker but no target it is not yet checkable"
  run_cmd bash "$TOPO" --propose ""
  expect_exit 0
  expect_no_out "id: technique-breadth"
  expect_out "  #   technique-breadth"

t "propose: a dimension read only in CI (accessibility, per-pr) is not yet checkable, even with its surface"
  run_cmd bash "$TOPO" --propose ui
  expect_exit 0
  expect_no_out "id: accessibility"
  expect_out "  #   accessibility"
  run_cmd bash "$TOPO" --propose ""
  expect_no_out "accessibility"

t "propose: dependencies recommends licence-compliance with the empty allow-list to fill"
  run_cmd bash "$TOPO" --propose dependencies
  expect_exit 0
  expect_out "  # licence-compliance: recommended, because the dependencies surface was detected
  - id: licence-compliance
    mode: enforce
    standard: \"allow-list:\"
  #   fill in the allow-list"
  run_cmd bash "$TOPO" --propose ui
  expect_no_out "id: licence-compliance"

t "propose: a yes without filling the allow-list in is caught; filled, it passes"
  run_cmd bash "$TOPO" --propose dependencies
  P="$TEST_TMP/proposed-$RANDOM.md"; printf 'dimensions:\n%s\n' "$OUTPUT" > "$P"
  run_cmd bash "$TOPO" "$P"
  expect_exit 1
  expect_out "QT9 allow-list licence-compliance"
  sed -i 's/standard: "allow-list:"/standard: "allow-list: MIT"/' "$P"
  run_cmd bash "$TOPO" "$P"
  expect_exit 0

t "propose: one that fits with no checker is listed as not yet checkable, never proposed"
  run_cmd bash "$TOPO" --propose ""
  expect_out "  # Not yet checkable: these fit this project, but nothing measures them against a target yet, so they stay off:"
  expect_out "  #   supply-chain"
  expect_no_out "id: supply-chain"

t "propose: a covered dimension is excluded, even when it fits and has a checker"
  run_cmd bash "$TOPO" --propose dependencies --covered licence-compliance=.licensee.json,technique-breadth=x.cfg
  expect_exit 0
  expect_no_out "id: licence-compliance"
  expect_no_out "id: technique-breadth"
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
  expect_no_out "Not yet checkable"

# ---------------------------------------------------------------------------
# The evidence line (scripts/quality-evidence.sh runs the scan itself)
# ---------------------------------------------------------------------------

# mk_task -- T, a no-spec task in R with a clean Quality Steps block.
mk_task() {
  mkdir -p "$R/.sparkle/tasks"
  T="$R/.sparkle/tasks/l.md"
  printf -- '---\nslug: l\n---\n# Task: l\n\n## Quality Steps\n\n' > "$T"
  printf -- '- verifier: PASS {tests: 3/3, build: n/a, lint: pass, spec: n/a, preexisting_failures: 0}\n' >> "$T"
  printf -- '- standards: no Blockers {security: pass, observability: n/a — no service code, llm_surface: no, api_security: n/a, llm_security: n/a}\n' >> "$T"
  printf -- '- adversarial: CLEAN {guard: pass}\n\n## Notes\n\nafter\n' >> "$T"
}
run_qe() {
  OUTPUT=$(cd "$R" && bash "$QE" --quality "$Q" "$T" --no-spec 2>&1); STATUS=$?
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
  expect_lc '  - licence-compliance | enforce | scripts/licence-scan.sh | 1 | 0 | fail'

t "evidence: no violation passes"
  mk_r; mk_q "$ALLOW"; change_deps; mk_task
  sbom "$(comp a "$(lid MIT)")"
  run_qe
  expect_lc '  - licence-compliance | enforce | scripts/licence-scan.sh | 0 | 0 | pass'

t "evidence: no dependency change is skipped"
  mk_r; mk_q "$ALLOW"; mk_task
  run_qe
  expect_lc '  - licence-compliance | enforce | scripts/licence-scan.sh | - | 0 | skipped — no dependency change'

t "evidence: a missing SBOM is not covered, and the lines are still written"
  mk_r; mk_q "$ALLOW"; change_deps; mk_task
  run_qe
  expect_exit 0
  case "$LC" in
    "  - licence-compliance | enforce | scripts/licence-scan.sh | - | 0 | not covered — no SBOM at $SBOM_REL"*) _ok ;;
    *) _no "not covered" "$LC" ;;
  esac

t "evidence: advise reads the count too, and never blocks"
  mk_r; mk_q "$ALLOW" advise; change_deps; mk_task
  sbom "$(comp copyleft "$(lid GPL-3.0-only)")"
  run_qe
  expect_lc '  - licence-compliance | advise | scripts/licence-scan.sh | 1 | 0 | fail'

t "evidence: off by default, an unmodified project gets no licence line"
  mk_r; change_deps; mk_task
  Q=$(mktemp "$TEST_TMP/quality.XXXXXX"); printf 'dimensions: []\n' > "$Q"
  sbom "$(comp copyleft "$(lid GPL-3.0-only)")"
  run_qe
  expect_exit 0
  [ -z "$LC" ] && _ok || _no "no licence-compliance line" "$LC"
