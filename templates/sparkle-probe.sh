#!/usr/bin/env bash
# sparkle-probe.sh — Sparkle consolidated environment probe.
#
# Read-only on the repo (it fetches with --prune). Runs the entire init/discovery gather in ONE invocation so the
# whole sequence costs at most a single permission prompt instead of one per
# compound command. /sparkle:ignite runs this after pre-provisioning permission
# patterns (see context/ignite/ignite-flow.md § Discovery); it runs with no prompt when the
# session is in auto mode, and otherwise prompts once like any other bash call.
#
# Output is a flat, grep-friendly `KEY: value` / `SECTION ===` report. It never
# writes to the working tree and never exits non-zero — every probe is best-effort and
# failures degrade to an empty/`(none)` value so the caller can always parse it.
# `=== QUALITY ===` lists the quality configs the project already has
# (`covered: <dimension-id> <path>`), for ignite's topology step; the last section, `=== DOCS ===`,
# lists the project's own docs (`doc: <path> | <lines> | blob <id> | <first H1>`).
#
# Usage: bash "${CLAUDE_PLUGIN_ROOT}/templates/sparkle-probe.sh" [metadata_branch]  (run in place; never copied into a project)
#   metadata_branch defaults to the remote HEAD branch, else `main`.

set +e  # never abort the probe on a failed sub-probe
q() { "$@" 2>/dev/null; }   # quiet runner

# unignored: reads paths on stdin (one per line, as `find .` prints them) and prints those git
# does not ignore, so a signal that globs the tree never fires on a gitignored file (a scratch
# `.untracked/report.html` is not a web surface). Outside a git repo nothing is ignored, so every
# path passes. Paths are checked in one `git check-ignore --stdin` call.
unignored() {
  local all ign
  all=$(cat)
  if [ -n "$all" ] && q git rev-parse --is-inside-work-tree | grep -q true; then
    # core.quotepath=off keeps a non-ASCII path as written, so it matches the find line (BUG-501)
    ign=$(printf '%s\n' "$all" | q git -c core.quotepath=off check-ignore --stdin)
    if [ -n "$ign" ]; then
      printf '%s\n' "$all" | grep -vxFf <(printf '%s\n' "$ign")
      return 0
    fi
  fi
  [ -z "$all" ] || printf '%s\n' "$all"
}

echo "Sparkle-PROBE v1"
echo "probe_time_epoch: $(q date +%s)"

# ---- Synchronous fetch (mutating command policy) ----
# Run first, reported under === FETCH ===, so the default branch below is read after it: a repo
# that was never cloned has no refs/remotes/origin/HEAD until a fetch (or a remote query) gives it.
fetch_line="fetched: false (no remote)"
if q git remote get-url origin >/dev/null; then
  if q git fetch origin --prune >/dev/null 2>&1; then
    fetch_line="fetched: true"
  else
    fetch_line="fetched: false (offline or no access)"
  fi
fi

# ---- GIT base ----
echo "=== GIT ==="
if q git rev-parse --is-inside-work-tree | grep -q true; then
  echo "is_git_repo: true"
  echo "repo_root: $(q git rev-parse --show-toplevel)"
  echo "repo_name: $(basename "$(q git rev-parse --show-toplevel)")"
  echo "current_branch: $(q git branch --show-current)"
  echo "remote_url: $(q git remote get-url origin || echo '(none)')"
  # default branch, first that answers: the origin/HEAD target; the remote's own HEAD
  # (`ref: refs/heads/<branch>`); the current branch; main
  defbranch="$(q git symbolic-ref --quiet refs/remotes/origin/HEAD | sed 's#refs/remotes/origin/##')"
  if [ -z "$defbranch" ] && [ "$fetch_line" = "fetched: true" ]; then
    defbranch="$(q git ls-remote --symref origin HEAD | awk '/^ref:/ { sub("^refs/heads/", "", $2); print $2; exit }')"
  fi
  [ -z "$defbranch" ] && defbranch="$(q git symbolic-ref --quiet --short HEAD)"
  [ -z "$defbranch" ] && defbranch="main"
  echo "default_branch: $defbranch"
else
  echo "is_git_repo: false"
fi

META="${1:-$defbranch}"
[ -z "$META" ] && META="main"
echo "assumed_metadata_branch: $META"

# ---- Clean-tree gate (the clean-tree rule): uncommitted Sparkle edits in THIS worktree ----
echo "=== STATUS ==="
echo "porcelain_sparkle:"
q git status --porcelain -- .sparkle/ | sed 's/^/  /'
echo "porcelain_all_count: $(q git status --porcelain | wc -l | tr -d ' ')"

echo "=== FETCH ==="
echo "$fetch_line"

# ---- In-flight work (local + remote) ----
# A task's branch is <type>/<slug>. The types come from scripts/lib/task-branch.sh, the one reader
# of that set; Sparkle's own branches are sparkle/*, listed too. When the set cannot be read, every
# branch with a slash is listed, so in-flight work is never hidden.
echo "=== INFLIGHT ==="
inflight_globs=()
if . "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/task-branch.sh" 2>/dev/null && tb_load 2>/dev/null; then
  while IFS= read -r t; do [ -n "$t" ] && inflight_globs+=("$t/*"); done < <(tb_types)
  inflight_globs+=("sparkle/*")
fi
[ "${#inflight_globs[@]}" -gt 0 ] || { inflight_globs=("*/*"); echo "task_types: unknown (listing every branch with a slash)"; }
echo "local_branches:"
q git branch --list "${inflight_globs[@]}" --format='  %(refname:short)'
echo "remote_branches:"
q git ls-remote --heads origin "${inflight_globs[@]}" 2>/dev/null | awk '{sub("^refs/heads/", "", $2); print "  remote: origin/"$2}'

echo "=== WORKTREES ==="
q git worktree list --porcelain | sed 's/^/  /'

# ---- Sparkle presence / structure version ----
echo "=== MB ==="
[ -d .sparkle ] && echo "sparkle_exists: true" || echo "sparkle_exists: false"
[ -f CLAUDE.md ] && echo "claude_md_exists: true" || echo "claude_md_exists: false"
[ -f .sparkle/sparkle-config.md ] && echo "project_config_present: true" || echo "project_config_present: false"
[ -f .sparkle/c4/c4-glossary.md ] && echo "c4_glossary_present: true" || echo "c4_glossary_present: false"

# ---- Codebase maturity (greenfield vs brownfield classification) ----
echo "=== MATURITY ==="
src_count=$(q find . -type f \( -name '*.py' -o -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' -o -name '*.go' -o -name '*.rs' -o -name '*.java' -o -name '*.rb' -o -name '*.php' -o -name '*.cs' -o -name '*.vue' \) -not -path '*/.git/*' -not -path '*/node_modules/*' -not -path '*/.venv/*' -not -path '*/bin/*' -not -path '*/obj/*' | unignored | wc -l | tr -d ' ')
echo "source_file_count: ${src_count:-0}"
echo "commit_count: $(q git rev-list --count HEAD || echo 0)"
echo "contributor_count: $(q git log --format='%ae' | sort -u | wc -l | tr -d ' ')"

# ---- PR CLI availability + auth (provider detection) ----
echo "=== PRCLI ==="
if command -v gh >/dev/null 2>&1; then
  q gh auth status >/dev/null 2>&1 && echo "gh: authed" || echo "gh: present-unauthed"
else echo "gh: absent"; fi
command -v glab >/dev/null 2>&1 && echo "glab: present" || echo "glab: absent"
command -v bb   >/dev/null 2>&1 && echo "bb: present"   || echo "bb: absent"

# ---- jq: Sparkle's hooks read their input with it, and without it they block git commit and push ----
echo "=== HOOKS ==="
if command -v jq >/dev/null 2>&1; then echo "jq: present"
else echo "jq: missing (install: winget install jqlang.jq | brew install jq | sudo apt-get install jq -- https://jqlang.org/download/)"; fi

# ---- Ecosystem manifests (for dev-tool permission patterns) ----
echo "=== ECOSYSTEM ==="
for m in package.json tsconfig.json pyproject.toml setup.py requirements.txt go.mod Cargo.toml pom.xml build.gradle Gemfile composer.json; do
  [ -f "$m" ] && echo "manifest: $m"
done
# .NET keeps its project files in subfolders, so these are found up to four folders down, build
# output and installed packages skipped: one line each, sorted, paths without a leading ./
# (context/licence-sbom-tools.md's .NET row; docs/quality-programme-design.md § .NET in the SBOM table).
q find . -maxdepth 4 \( -name bin -o -name obj -o -name .git -o -name node_modules \) -prune -o -type f \
  \( -name '*.sln' -o -name '*.slnx' -o -name '*.csproj' -o -name '*.fsproj' -o -name '*.vbproj' \
     -o -name Directory.Packages.props -o -name Directory.Build.props -o -name Directory.Build.targets \
     -o -name packages.config \) -print | unignored | sed 's#^\./##' | LC_ALL=C sort | sed 's/^/manifest: /'
# web/UI surface signal (for E2E offer). A package.json counts (Node projects are web by default).
# A tracked .html counts only with a web signal beside it: an index.html at a site root (the repo
# root, public/ or src/), or a web framework named in a Python, Ruby, PHP or .NET manifest. A stray
# .html under tools/, docs/ or templates/ (a file a script fills in) is not a web app.
web_surface=unlikely
if [ -f package.json ]; then web_surface=likely
elif [ -n "$(q find . -maxdepth 2 -name '*.html' -not -path '*/.git/*' | unignored | head -1)" ]; then
  if [ -n "$(q find . -maxdepth 2 -name index.html \( -path './index.html' -o -path './public/*' -o -path './src/*' \) | unignored | head -1)" ]; then
    web_surface=likely
  else
    web_fw='django|flask|fastapi|starlette|streamlit|gradio|tornado|aiohttp|pyramid|bottle|sanic|nicegui|rails|sinatra|laravel/framework|symfony/framework-bundle|Microsoft\.AspNetCore|Microsoft\.NET\.Sdk\.Web|Blazor'
    for m in pyproject.toml requirements.txt setup.py setup.cfg Pipfile Gemfile composer.json; do
      [ -f "$m" ] && q grep -qiE "(^|[^a-z0-9_./-])($web_fw)([^a-z0-9_-]|$)" "$m" && { web_surface=likely; break; }
    done
    if [ "$web_surface" = unlikely ] && [ -n "$(q find . -maxdepth 4 \( -name bin -o -name obj -o -name .git -o -name node_modules \) -prune -o -type f -name '*.csproj' -print | unignored | head -1)" ]; then
      q find . -maxdepth 4 \( -name bin -o -name obj -o -name .git -o -name node_modules \) -prune -o -type f -name '*.csproj' -print | unignored | while IFS= read -r c; do
        grep -qE "$web_fw" "$c" && echo "$c"
      done | grep -q . && web_surface=likely
    fi
  fi
fi
echo "web_surface: $web_surface"

# ---- What the project already covers outside Sparkle
# (docs/quality-programme-design.md § The baseline). One `covered: <dimension-id> <path>` line per config
# found, so ignite's topology proposal says "covered outside Sparkle by <path>" instead of
# "nothing checks it yet". A config file says a tool is set up; it is never a reading, so this
# only prints. File names are the tools' own documented ones (that design section cites each).
echo "=== QUALITY ==="
qfound=0
covered() { echo "covered: $1 ${2#./}"; qfound=1; }
has() { [ -f "$1" ] && q grep -qE "$2" "$1"; }
lint() { covered readability-complexity "$1"; covered code-smells "$1"; }

# diff-coverage: coverage.py's own files, its sections in shared ones; a jest, vitest, nyc or
# c8 config only when it sets a threshold; Codecov's file in any of its three folders.
for f in .coveragerc .coveragerc.toml; do [ -f "$f" ] && covered diff-coverage "$f"; done
for f in setup.cfg tox.ini; do has "$f" '^\[coverage:' && covered diff-coverage "$f"; done
has pyproject.toml '^\[tool\.coverage' && covered diff-coverage pyproject.toml
for f in jest.config.js jest.config.ts jest.config.mjs jest.config.mts jest.config.cjs jest.config.cts jest.config.json; do
  has "$f" 'coverageThreshold' && covered diff-coverage "$f"
done
for f in vitest.config.ts vitest.config.mts vitest.config.cts vitest.config.js vitest.config.mjs vitest.config.cjs \
         vite.config.ts vite.config.mts vite.config.cts vite.config.js vite.config.mjs vite.config.cjs; do
  has "$f" 'thresholds' && covered diff-coverage "$f"
done
for f in .nycrc .nycrc.json .nycrc.yaml .nycrc.yml nyc.config.js nyc.config.cjs nyc.config.mjs .c8rc .c8rc.json; do
  has "$f" 'check-coverage|checkCoverage' && covered diff-coverage "$f"
done
has package.json '"(coverageThreshold|check-coverage|checkCoverage)"' && covered diff-coverage package.json
for d in . dev .github; do
  for f in codecov.yml .codecov.yml; do [ -f "$d/$f" ] && covered diff-coverage "$d/$f"; done
done

# supply-chain: Dependabot's file (only in .github/), and Renovate's file names.
[ -f .github/dependabot.yml ] && covered supply-chain .github/dependabot.yml
for f in renovate.json renovate.jsonc renovate.json5 .github/renovate.json .github/renovate.jsonc .github/renovate.json5 \
         .gitlab/renovate.json .gitlab/renovate.jsonc .gitlab/renovate.json5 .renovaterc .renovaterc.json .renovaterc.jsonc .renovaterc.json5; do
  [ -f "$f" ] && covered supply-chain "$f"
done

# readability-complexity and code-smells: a linter's config. ESLint (flat and eslintrc), Ruff,
# flake8, Pylint, golangci-lint, RuboCop.
for f in eslint.config.js eslint.config.mjs eslint.config.cjs eslint.config.ts eslint.config.mts eslint.config.cts \
         .eslintrc.js .eslintrc.cjs .eslintrc.yaml .eslintrc.yml .eslintrc.json \
         ruff.toml .ruff.toml .flake8 pylintrc .pylintrc pylintrc.toml .pylintrc.toml \
         .golangci.yml .golangci.yaml .golangci.toml .golangci.json .rubocop.yml; do
  [ -f "$f" ] && lint "$f"
done
has package.json '"eslintConfig"' && lint package.json
has pyproject.toml '^\[tool\.(ruff|pylint)' && lint pyproject.toml
for f in setup.cfg tox.ini; do has "$f" '^\[(flake8\]|pylint\.)' && lint "$f"; done

# The api surface: an OpenAPI (or Swagger 2.0) document, found by the
# root field the specification requires, in the first 4 KB of any JSON or YAML file. The field
# must carry its version (openapi 3.x, swagger "2.0") and, in JSON, sit at the root's indent
# (at most 4 columns, or just after the opening brace): a package.json depending on the npm
# `swagger` package, or a YAML `swagger:` settings block, is not an API document (bug hunt
# 2026-11-06, BUG-255). It covers no dimension: the document is what Sparkle's own
# api-compatibility and interoperability checkers read (docs/quality-programme-design.md § API design conformance),
# so ignite proposes them for it rather than calling them covered. scripts/lib/api-spec.sh
# holds the same two oas_re lines (tests/scripts/api-spec-lint.test.sh keeps them equal).
oas_re="^(openapi:[[:space:]]*['\"]?3\.|swagger:[[:space:]]*['\"]?2\.0)"
oas_re="$oas_re|^(\{[[:space:]]*|[[:space:]]{0,4})\"(openapi\"[[:space:]]*:[[:space:]]*\"3\.|swagger\"[[:space:]]*:[[:space:]]*\"2\.0\")"
oas=$(q find . -maxdepth 4 \( -name .git -o -name node_modules -o -name .venv -o -name vendor \) -prune -o \
        -type f \( -name '*.json' -o -name '*.yaml' -o -name '*.yml' \) -print | unignored | sed 's#^\./##' | LC_ALL=C sort |
      while IFS= read -r f; do
        head -c 4096 "$f" 2>/dev/null | LC_ALL=C sed $'1s/^\xEF\xBB\xBF//' | grep -qE "$oas_re" && printf '%s\n' "$f"
      done)
if [ -n "$oas" ]; then
  while IFS= read -r f; do
    echo "surface: api $f"
  done <<< "$oas"
fi
[ "$qfound" = 0 ] && echo "covered: (none)"

# ---- The project's own docs. One `doc: <path> | <lines> | blob <12 hex> |
# <first H1, or ->` line each, for ignite's doc digests and the profile's Sources table. The list
# is scripts/lib/profile.sh's profile_docs: tracked files only (git ls-files), so a gitignored
# path never counts. The blob is the file's id at HEAD (the index, before a first commit), the
# one scripts/profile-check.sh compares.
echo "=== DOCS ==="
probe_dir=$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd)
docs=""
if [ -f "$probe_dir/../scripts/lib/profile.sh" ]; then
  # shellcheck source=../scripts/lib/profile.sh
  . "$probe_dir/../scripts/lib/profile.sh"
  docs=$(profile_docs . 2>/dev/null)
fi
if [ -n "$docs" ]; then
  while IFS= read -r f; do
    [ -f "$f" ] || continue
    lines=$(awk 'END { print NR }' "$f" 2>/dev/null)
    blob=$(q git rev-parse "HEAD:$f" | cut -c1-12)
    [ -n "$blob" ] || blob=$(q git ls-files -s -- "$f" | awk '{ print substr($2, 1, 12) }')
    case "$f" in
      *.yml|*.yaml|.editorconfig|*/.editorconfig) h1="-" ;;
      *) h1=$(grep -m1 '^# ' "$f" 2>/dev/null | sed 's/^# *//' | tr -d '\r'); [ -n "$h1" ] || h1="-" ;;
    esac
    echo "doc: $f | ${lines:-0} | blob ${blob:--} | $h1"
  done <<< "$docs"
else
  echo "doc: (none)"
fi
echo "=== END ==="