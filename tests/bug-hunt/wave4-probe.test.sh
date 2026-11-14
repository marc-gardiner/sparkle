#!/usr/bin/env bash
# Repro cases from wave 4 of the 2026-11-13 bug hunt, hunter F: the ignite probe, the PR body
# guard, the dependency audit and the docs style check. Not fixed yet. Gated by bug_gate
# (tests/bug-hunt/gate.sh). Run with:
#   SPARKLE_BUGHUNT=1 bash tests/run.sh tests/bug-hunt/wave4-probe

. "$(dirname "$0")/gate.sh"

ROOT=$(cd "$(dirname "$ASSERT")/../.." && pwd)
PRB="$ROOT/templates/sparkle-probe.sh"
PRG="$ROOT/scripts/pr-body-guard.sh"
AUDIT="$ROOT/scripts/dependency-audit.sh"
DSC="$ROOT/scripts/docs-style-check.sh"

# probe_in <dir> -- OUTPUT, the probe's report run in <dir>.
probe_in() { OUTPUT=$(cd "$1" && bash "$PRB" 2>&1); STATUS=$?; }

# repo_on <branch> -- R, a repo with one commit whose only branch is <branch>.
repo_on() {
  R=$(mktemp -d "$TEST_TMP/repo.XXXXXX")
  git -C "$R" init -q -b "$1"
  git -C "$R" config user.email "test@example.invalid"
  git -C "$R" config user.name "Sparkle Test"
  git -C "$R" config commit.gpgsign false
  git -C "$R" config core.autocrlf false
  git -C "$R" commit -q --allow-empty -m base
}

# ---------------------------------------------------------------------------------------------
# Control (runs always): on a repo whose branch is main, the probe says main.
# ---------------------------------------------------------------------------------------------
t "control: a repo on main with no remote reports default_branch: main"
  repo_on main
  probe_in "$R"
  expect_out "default_branch: main"

# ---------------------------------------------------------------------------------------------
# BUG-500  templates/sparkle-probe.sh lines 51-54 (default branch) and 70-75 (the fetch)
#
# The default branch is read from refs/remotes/origin/HEAD BEFORE the probe fetches, and when
# that ref is missing the probe prints `main`, whatever the repo's branch is. origin/HEAD exists
# only after a clone (or a fetch on a recent git); a repo made with `git init` + `git remote add`
# + `git push` has none on the first run. context/ignite/ignite-flow.md line 191 says the fallback
# is "current branch / main". Ignite proposes `metadata_branch: main` and `protected_branches:
# [main]` from it (line 229), so on a master repo the real default branch is unprotected.
# ---------------------------------------------------------------------------------------------
t "BUG-500: a repo whose only branch is master, no remote, reports default_branch: master"
  if bug_gate "BUG-500"; then
    repo_on master
    probe_in "$R"
    expect_out "default_branch: master"
  fi
t "BUG-500: a pushed master repo with no origin/HEAD yet reports default_branch: master on the first run"
  if bug_gate "BUG-500"; then
    repo_on master
    O=$(mktemp -d "$TEST_TMP/origin.XXXXXX")
    git init -q --bare -b master "$O"
    git -C "$R" remote add origin "$O"
    git -C "$R" push -q origin master 2>/dev/null
    probe_in "$R"
    expect_out "default_branch: master"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-501  templates/sparkle-probe.sh `unignored`, line 31 (`git check-ignore --stdin`)
#
# git check-ignore prints a non-ASCII path in its quoted form ("./scr\303\244tch/openapi.yaml",
# observed with git 2.52), so `grep -vxFf` never matches it and the ignored file passes the
# filter. Every signal that globs the tree reads gitignored files under such a folder: the
# source count, the .NET manifests, and `surface: api`, which makes ignite propose the API
# checkers for a document nobody tracks. Same class as BUG-321 / BUG-331 (core.quotepath).
# ---------------------------------------------------------------------------------------------
oas_repo() {
  repo_on main
  mkdir -p "$R/$1"
  printf '%s/\n' "$1" > "$R/.gitignore"
  printf 'openapi: 3.0.0\ninfo:\n  title: t\n' > "$R/$1/openapi.yaml"
}
t "control: an OpenAPI document in a gitignored ASCII folder is not a surface"
  oas_repo scratch
  probe_in "$R"
  expect_no_out "surface: api"
t "BUG-501: an OpenAPI document in a gitignored non-ASCII folder is not a surface"
  if bug_gate "BUG-501"; then
    oas_repo "scrätch"
    probe_in "$R"
    expect_no_out "surface: api"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-502  scripts/pr-body-guard.sh B3, B3_RE (line 232)
#
# § 1.2 asks for a breaking change to be stated "in one bolded sentence". B3_RE matches a bold
# span only when it closes right after the word (`**Breaking**:`, `**Breaking:**`,
# `**Breaking change**`). A whole bolded sentence, `**Breaking: existing installs must re-run
# ignite.**`, and the other Markdown bold, `__Breaking__:`, are not seen, so a breaking PR with
# no version bump passes B3. The sibling of BUG-110, whose fix covered three spellings.
# ---------------------------------------------------------------------------------------------
pr_repo() {
  repo_on main
  printf 'x\n' > "$R/a.txt"
  git -C "$R" add -A && git -C "$R" commit -qm change
  PBASE=$(git -C "$R" rev-parse HEAD~1)
}
pr_body() {
  B=$(mktemp "$TEST_TMP/body.XXXXXX")
  printf '## Intent\n\nA change. %s\n\n## Story\n\n- 🎯 **Goal** — why.\n\n## Verification\n\n- ✅ Tests pass.\n' "$1" > "$B"
}
run_prg() { OUTPUT=$(cd "$R" && bash "$PRG" "$B" "$PBASE" 2>&1); STATUS=$?; }

t "control: '**Breaking**: ...' with no version bump fails B3"
  pr_repo; pr_body '**Breaking**: existing installs must re-run ignite.'
  run_prg
  expect_exit 1
  expect_out "FAIL  B3"
t "BUG-502: a whole bolded breaking sentence with no version bump fails B3"
  if bug_gate "BUG-502"; then
    pr_repo; pr_body '**Breaking: existing installs must re-run ignite after this merges.**'
    run_prg
    expect_exit 1
    expect_out "FAIL  B3"
  fi
t "BUG-502: '__Breaking__: ...' (underscore bold) with no version bump fails B3"
  if bug_gate "BUG-502"; then
    pr_repo; pr_body '__Breaking__: existing installs must re-run ignite.'
    run_prg
    expect_exit 1
    expect_out "FAIL  B3"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-503  scripts/dependency-audit.sh, the package.json walk (lines 223-235)
#
# A package.json counts as read when a lockfile sits "in its folder or above". A root lockfile
# covers a nested package.json only when the root declares it a workspace; otherwise the nested
# project is separate and its packages are in no lockfile OSV-Scanner reads. Here the root holds
# tooling (package.json + package-lock.json), app/ is its own project with no lockfile, and the
# root declares no workspaces. OSV-Scanner reads only the root lock, finds nothing, and
# supply-chain reads `0 | 0 | pass` with app/'s dependencies never checked.
# ---------------------------------------------------------------------------------------------
STUB=$(mktemp -d "$TEST_TMP/stub.XXXXXX")
cat > "$STUB/osv-scanner" <<'EOF'
#!/usr/bin/env bash
if [ "${1:-}" = --version ]; then printf 'osv-scanner version: 2.7.0\n'; exit 0; fi
printf '{"results":[{"source":{"path":"package-lock.json","type":"lockfile"},"packages":[{"package":{"name":"prettier","version":"3.0.0","ecosystem":"npm"}}]}]}\n'
exit 0
EOF
chmod +x "$STUB/osv-scanner"
QF=$(mktemp "$TEST_TMP/quality.XXXXXX")
printf '# Quality\n\n```yaml\ndimensions:\n  - id: supply-chain\n    mode: advise\n  - id: tech-debt-freshness\n    mode: off\n```\n' > "$QF"
# npm_repo <root package.json> -- R: that root package.json, a root package-lock.json, and
# app/package.json (a dependency, no lockfile), committed.
npm_repo() {
  repo_on main
  printf '%s\n' "$1" > "$R/package.json"
  printf '{"lockfileVersion":3,"packages":{"":{}}}\n' > "$R/package-lock.json"
  mkdir -p "$R/app"
  printf '{"name":"app","dependencies":{"lodash":"4.17.15"}}\n' > "$R/app/package.json"
  git -C "$R" add -A && git -C "$R" commit -qm deps
}
run_audit() { OUTPUT=$(PATH="$STUB:$PATH" bash "$AUDIT" --quality "$QF" "$R" 2>&1); STATUS=$?; }

t "control: a package.json with no lockfile anywhere is not covered"
  repo_on main
  printf '{"name":"x"}\n' > "$R/package.json"
  git -C "$R" add -A && git -C "$R" commit -qm deps
  run_audit
  expect_exit 2
  expect_out "supply-chain | advise | scripts/dependency-audit.sh | - | 0 | not covered"
t "BUG-503: a nested package.json the root declares no workspace for is not covered by the root lock"
  if bug_gate "BUG-503"; then
    npm_repo '{"name":"tools","devDependencies":{"prettier":"3.0.0"}}'
    run_audit
    expect_exit 2
    expect_out "supply-chain | advise | scripts/dependency-audit.sh | - | 0 | not covered"
    expect_no_out "| 0 | 0 | pass"
  fi

# ---------------------------------------------------------------------------------------------
# BUG-504  scripts/docs-style-check.sh prose.awk, the fence rule `line ~ /^[ ]*(```|~~~)/`
#
# Any fence line flips in/out of a code block. A four-backtick block that shows a three-backtick
# block (Markdown about Markdown, as docs/writing-guide.md lines 72-79 does) is closed early by
# the inner fence, so the inner example is read as prose. `simply` in that example is a
# `filler` finding, and filler blocks: exit 1 on a doc with no filler in its prose. Same class
# as BUG-311 (doc-accuracy's ANCHOR_AWK).
# ---------------------------------------------------------------------------------------------
# style_repo <README body> -- R holding that README.md, and BL, an empty baseline.
style_repo() {
  repo_on main
  printf '%s\n' "$1" > "$R/README.md"
  BL=$(mktemp "$TEST_TMP/baseline.XXXXXX")
}
t "control: 'simply' inside a plain code block is not a filler finding"
  style_repo $'# Readme\n\nRun it like this.\n\n```\nsimply run make\n```\n'
  run_cmd bash "$DSC" --repo "$R" --baseline "$BL"
  expect_exit 0
t "BUG-504: 'simply' inside a three-backtick block shown in a four-backtick block is not a finding"
  if bug_gate "BUG-504"; then
    style_repo $'# Readme\n\nA command block looks like this.\n\n````markdown\n```\nsimply run make\n```\n````\n'
    run_cmd bash "$DSC" --repo "$R" --baseline "$BL"
    expect_exit 0
    expect_no_out "[filler]"
  fi
