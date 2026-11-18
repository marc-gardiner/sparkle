#!/usr/bin/env bash
# Tests for scripts/doc-accuracy.sh, documentation-accuracy's reading (ROADMAP.md Phase 87 Wave 4;
# docs/quality-programme-design.md § Documentation accuracy, read from the docs): the references in a project's README, CONTRIBUTING and
# docs/ Markdown that do not resolve after a change.
#
# Each case is a fresh repo D: files written with put, committed as the base with base, then
# changed in the working tree as a phase changes it before its commit. Every case that counts a
# broken reference has a control beside it: a reference of the same kind that resolves, in the
# same run, which must not be named.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
DA="$REPO_ROOT/scripts/doc-accuracy.sh"

gc() { git -C "$1" -c user.name=t -c user.email=t@example.com "${@:2}"; }
# mk_d -- D, a fresh repo with no commit yet.
mk_d() { D=$(mktemp -d "$TEST_TMP/d.XXXXXX"); git -C "$D" init -q; git -C "$D" config core.autocrlf false; }
# put <path> <text> -- write <text> and a newline to D/<path>.
put() { mkdir -p "$(dirname "$D/$1")"; printf '%s\n' "$2" > "$D/$1"; }
base() { gc "$D" add -A && gc "$D" commit -qm base; }
run_da() { OUTPUT=$(bash "$DA" "$@" "$D" 2>&1); STATUS=$?; }

# ---------------------------------------------------------------------------
# Usage and the missing cases
# ---------------------------------------------------------------------------

t "usage: no repo exits 2 with no docs: line"
  OUTPUT=$(bash "$DA" 2>&1); STATUS=$?
  expect_exit 2
  expect_out "usage"
  expect_no_out "docs:"

t "usage: an override flag is refused"
  mk_d; put README.md '# R'; base
  run_da --force
  expect_exit 2
  expect_out "there is no override"

t "not covered: a directory that is no git repository"
  D=$(mktemp -d "$TEST_TMP/plain.XXXXXX")
  run_da
  expect_exit 2
  expect_out "docs: not covered — not a git repository"

t "not covered: a base that is not a commit"
  mk_d; put README.md '# R'; base
  run_da --base no-such-ref
  expect_exit 2
  expect_out "docs: not covered — the base 'no-such-ref' is not a commit"

t "not covered: a doc in scope it cannot read"
  mk_d; put README.md '# R'; base
  put README.md '[x](gone.md)'; chmod 000 "$D/README.md"
  if [ -r "$D/README.md" ]; then
    echo 'skip  unreadable doc: chmod 000 leaves the file readable here (Windows, or root)'
  else
    run_da
    expect_exit 2
    expect_out "docs: not covered — could not read README.md"
  fi
  chmod 644 "$D/README.md"

t "skipped: no README, CONTRIBUTING or docs/ Markdown in the repo"
  mk_d; put notes.md '[x](gone.md)'; put src/a.py 'x'; base
  run_da
  expect_exit 0
  expect_out "docs: skipped — no README, CONTRIBUTING or docs/ Markdown in the repo"

t "skipped control: a README makes it a reading"
  mk_d; put README.md '# R'; base
  run_da
  expect_exit 0
  expect_out "docs: 0 unresolved reference(s) in 1 doc(s)"

# ---------------------------------------------------------------------------
# Links in a changed doc
# ---------------------------------------------------------------------------

t "link: a broken link in a changed README counts; the valid one beside it does not"
  mk_d; put src/a.py 'x'; put README.md '# R'; base
  put README.md 'See [a](src/a.py) and [b](src/b.py) and ![img](docs/pic.png).'
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:1: link src/b.py — no such file or directory: src/b.py"
  expect_out "unresolved: README.md:1: link docs/pic.png"
  expect_no_out "link src/a.py"
  expect_out "docs: 2 unresolved reference(s) in 1 doc(s)"

t "link: relative to the doc's own directory; a leading / is the repo root"
  mk_d; put src/a.py 'x'; put docs/b.md '# B'; put docs/guide.md '# G'; base
  put docs/guide.md '[up](../src/a.py) [here](b.md) [root](/src/a.py) [wrong](src/a.py)'
  run_da
  expect_exit 1
  expect_out "unresolved: docs/guide.md:1: link src/a.py — no such file or directory: docs/src/a.py"
  expect_out "docs: 1 unresolved reference(s)"

t "link: a reference definition is checked like a link"
  mk_d; put README.md '# R'; put src/a.py 'x'; base
  put README.md '[a]: src/a.py
[b]: <src/b.py> "title"
[c]: src/gone.py'
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:2: link src/b.py"
  expect_out "unresolved: README.md:3: link src/gone.py"
  expect_no_out "link src/a.py"

t "link: a ?query is dropped and %20 decoded"
  mk_d; put "docs/my file.md" '# M'; put README.md '# R'; base
  put README.md '[a](docs/my%20file.md?raw=1) [b](docs/no%20file.md)'
  run_da
  expect_exit 1
  expect_out "no such file or directory: docs/no file.md"
  expect_out "docs: 1 unresolved"

t "fail closed: a link that climbs out of the repo, a template and a machine path count as unclassified"
  mk_d; put README.md '# R'; put src/a.py 'x'; base
  put README.md '[out](../../outside.md) [tpl]({{site}}/a.md) [win](C:/x/a.md) [ok](src/a.py)'
  run_da
  expect_exit 1
  expect_out "unclassified ../../outside.md — climbs out of the repository"
  expect_out "unclassified {{site}}/a.md — a template or placeholder"
  expect_out "unclassified C:/x/a.md — a machine path"
  expect_out "docs: 3 unresolved"

# ---------------------------------------------------------------------------
# External URLs are left alone
# ---------------------------------------------------------------------------

t "url: an external link is never fetched and never counted; it is listed as not checked"
  mk_d; put README.md '# R'; base
  put README.md '[a](https://example.invalid/nope) [b](mailto:x@example.invalid) [c](//cdn.example.invalid/x.js)'
  run_da
  expect_exit 0
  expect_out "not checked: 3 external URL(s) (not fetched per phase)"
  expect_out "docs: 0 unresolved"

# ---------------------------------------------------------------------------
# Which docs are in scope
# ---------------------------------------------------------------------------

t "scope: a doc outside scope is not read; the same link under docs/ counts"
  mk_d; put README.md '# R'; base
  put notes.md '[x](gone.md)'
  put src/NOTES.md '[x](gone.md)'
  put .sparkle/README.md '[x](gone.md)'
  put vendor/lib/README.md '[x](gone.md)'
  put CLAUDE.md '[x](gone.md)'
  put docs/guide.md '[x](gone.md)'
  run_da
  expect_exit 1
  expect_out "unresolved: docs/guide.md:1: link gone.md"
  expect_no_out "notes.md"
  expect_no_out "NOTES.md"
  expect_no_out ".sparkle"
  expect_no_out "vendor"
  expect_no_out "CLAUDE.md"
  expect_out "docs: 1 unresolved reference(s) in 2 doc(s)"

t "scope: a CHANGELOG or ROADMAP under docs/ is not read, an edited one included; a guide beside them is"
  mk_d; put README.md '# R'; put docs/CHANGELOG.md '[old](gone-a.md)'; put docs/sub/Roadmap.md '[old](gone-b.md)'; base
  put docs/CHANGELOG.md '[old](gone-a.md) and more'
  put docs/sub/Roadmap.md '[old](gone-b.md) and more'
  put docs/guide.md '[x](gone-c.md)'
  put docs/changelog-notes.md '[x](gone-d.md)'
  run_da
  expect_exit 1
  expect_out "unresolved: docs/guide.md:1: link gone-c.md"
  expect_out "unresolved: docs/changelog-notes.md:1: link gone-d.md"
  expect_no_out "gone-a.md"
  expect_no_out "gone-b.md"

t "scope: a package README and a CONTRIBUTING file in any directory are read"
  mk_d; put README.md '# R'; base
  put packages/a/README.md '[x](gone.md)'
  put packages/a/CONTRIBUTING.md '[y](gone.md)'
  put node_modules/z/README.md '[z](gone.md)'
  run_da
  expect_exit 1
  expect_out "unresolved: packages/a/README.md:1: link gone.md"
  expect_out "unresolved: packages/a/CONTRIBUTING.md:1: link gone.md"
  expect_no_out "node_modules"

# ---------------------------------------------------------------------------
# A doc the change did not touch: only what the change broke
# ---------------------------------------------------------------------------

t "stale: a renamed file the untouched README still names counts"
  mk_d; put src/a.py 'x'; put src/keep.py 'x'; put README.md '[a](src/a.py) [k](src/keep.py)'; base
  gc "$D" mv src/a.py src/c.py
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:1: link src/a.py — no such file or directory: src/a.py (it resolved at HEAD)"
  expect_no_out "src/keep.py"
  expect_out "docs_checked: 1 (0 changed"

t "stale control: a rename no doc names counts nothing"
  mk_d; put src/a.py 'x'; put src/b.py 'x'; put README.md '[b](src/b.py)'; base
  gc "$D" mv src/a.py src/c.py
  run_da
  expect_exit 0
  expect_out "docs: 0 unresolved"

t "stale: a file deleted on disk, not staged, still counts"
  mk_d; put scripts/run.sh 'x'; put docs/guide.md 'Run `bash scripts/run.sh`.'; base
  rm "$D/scripts/run.sh"
  run_da
  expect_exit 1
  expect_out "unresolved: docs/guide.md:1: command scripts/run.sh — no such file: scripts/run.sh (it resolved at HEAD)"

t "stale: a reference already broken at the base, in an untouched doc, is not counted"
  mk_d; put src/a.py 'x'; put README.md '[old](src/never.py) [a](src/a.py)'; base
  rm "$D/src/a.py"
  run_da
  expect_exit 1
  expect_out "link src/a.py"
  expect_no_out "src/never.py —"
  expect_out "not counted: 1 reference(s) already broken at HEAD"
  expect_out "docs: 1 unresolved"

t "stale control: the same old break in a changed doc counts: a changed doc is checked whole"
  mk_d; put README.md '[old](src/never.py)'; base
  printf 'more\n' >> "$D/README.md"
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:1: link src/never.py"
  expect_out "not counted: 0"

t "--base: a committed change is measured from an older base"
  mk_d; put src/a.py 'x'; put README.md '[a](src/a.py)'; base
  first=$(git -C "$D" rev-parse HEAD)
  gc "$D" rm -q src/a.py && gc "$D" commit -qm gone
  run_da
  expect_exit 0
  expect_out "docs: 0 unresolved"
  run_da --base "$first"
  expect_exit 1
  expect_out "link src/a.py — no such file or directory: src/a.py (it resolved at $first)"

# ---------------------------------------------------------------------------
# Anchors
# ---------------------------------------------------------------------------

t "anchor: a same-file anchor that matches a heading passes; one that does not counts"
  mk_d; put README.md '# R'; base
  put README.md '# My Project

## Install it (fast)

[ok](#install-it-fast) [bad](#install)'
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:5: anchor #install — no heading or id 'install' in README.md"
  expect_no_out "#install-it-fast —"
  expect_out "docs: 1 unresolved"

t "anchor: a reworded heading breaks an untouched doc's link to it"
  mk_d; put docs/guide.md '# Guide

## Setup'; put README.md '[s](docs/guide.md#setup) [g](docs/guide.md#guide)'; base
  put docs/guide.md '# Guide

## Set up'
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:1: anchor docs/guide.md#setup — no heading or id 'setup' in docs/guide.md (it resolved at HEAD)"
  expect_no_out "#guide —"

t "anchor: duplicate headings get -1, an HTML id counts, a setext heading counts, fenced # lines do not"
  mk_d; put README.md '# R'; base
  put README.md '# Notes

## Notes

<a id="custom-spot"></a>

Usage
-----

```bash
# not-a-heading
```

[a](#notes) [b](#notes-1) [c](#custom-spot) [d](#usage) [e](#not-a-heading) [f](#notes-2)'
  run_da
  expect_exit 1
  expect_out "anchor #not-a-heading"
  expect_out "anchor #notes-2"
  expect_out "docs: 2 unresolved"

t "anchor: a fragment on a link to a source file is not checked; its path is"
  mk_d; put src/a.py 'x'; put README.md '# R'; base
  put README.md '[a](src/a.py#L10) [b](src/b.py#L1)'
  run_da
  expect_exit 1
  expect_out "link src/b.py#L1"
  expect_out "docs: 1 unresolved"

# ---------------------------------------------------------------------------
# Paths in code spans
# ---------------------------------------------------------------------------

t "path: a backticked path that is gone counts; one that is there, with a :line, does not"
  mk_d; put src/a.py 'x'; put README.md '# R'; base
  put README.md 'Edit `src/a.py:12` and `src/b.py`; the dir `src/` is there; `src/c.py:3-9` and `src/d.py#L4` are not.'
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:1: path src/b.py — no such file or directory"
  expect_out "unresolved: README.md:1: path src/c.py — no such file or directory"
  expect_out "unresolved: README.md:1: path src/d.py — no such file or directory"
  expect_out "docs: 3 unresolved"

t "path: a span whose first segment is nowhere is not read as a path"
  mk_d; put src/a.py 'x'; put README.md '# R'; base
  put README.md 'Send `text/html` from `origin/main` to `@scope/pkg`, see `/etc/hosts`.'
  run_da
  expect_exit 0
  expect_out "docs: 0 unresolved"

t "path: a ./ span is always a path, relative to the doc"
  mk_d; put docs/x.md '# X'; put docs/guide.md '# G'; base
  put docs/guide.md 'See `./x.md` and `./y.md`.'
  run_da
  expect_exit 1
  expect_out "path ./y.md"
  expect_no_out "path ./x.md"

t "path: a glob passes when anything matches it"
  mk_d; put scripts/a.sh 'x'; put README.md '# R'; base
  put README.md 'All of `scripts/*.sh`, none of `scripts/*.py`.'
  run_da
  expect_exit 1
  expect_out "path scripts/*.py"
  expect_out "docs: 1 unresolved"

t "path: a path in a fenced block (a tree, sample output) is not read"
  mk_d; put src/a.py 'x'; put README.md '# R'; base
  put README.md '```text
src/gone.py
```

```bash
cat src/gone.py
```'
  run_da
  expect_exit 0
  expect_out "docs: 0 unresolved"

# ---------------------------------------------------------------------------
# Commands
# ---------------------------------------------------------------------------

PKG='{"name": "p", "scripts": {"build": "tsc", "lint": "eslint ."}}'

t "command: npm run names a package.json script; a missing one counts"
  mk_d; put package.json "$PKG"; put README.md '# R'; base
  put README.md 'Run `npm run build`, then `npm run deploy`.'
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:1: command deploy — no script 'deploy' in package.json"
  expect_no_out "command build"

t "command: a shell fence is read line by line, with a prompt, && and run-script"
  mk_d; put package.json "$PKG"; put README.md '# R'; base
  put README.md '```console
$ npm run lint && npm run-script tests
pnpm run build; pnpm run nope
```

```python
npm run fake
```'
  run_da
  expect_exit 1
  expect_out "command tests — no script 'tests'"
  expect_out "command nope — no script 'nope'"
  expect_no_out "command fake"
  expect_out "docs: 2 unresolved"

t "command: a doc in a package looks at its own package.json and up"
  mk_d; put package.json "$PKG"; put packages/a/package.json '{"scripts": {"serve": "x"}}'; put packages/a/README.md '# A'; base
  put packages/a/README.md '`npm run serve` and `npm run build` and `npm run nope`'
  run_da
  expect_exit 1
  expect_out "command nope — no script 'nope' in packages/a/package.json, package.json"
  expect_out "docs: 1 unresolved"

t "command: a workspace option looks in every package.json"
  mk_d; put package.json '{"scripts": {}}'; put packages/a/package.json '{"scripts": {"serve": "x"}}'; put README.md '# R'; base
  put README.md '`npm run serve -w packages/a` and `npm run nope --workspace packages/a`'
  run_da
  expect_exit 1
  expect_out "command nope"
  expect_out "docs: 1 unresolved"

t "fail closed: a package.json that does not parse resolves no script, and says so"
  mk_d; put package.json '{"scripts": {"build": '; put README.md '# R'; base
  put README.md '`npm run build`'
  run_da
  expect_exit 1
  expect_out "command build — no script 'build' found, and package.json could not be parsed"

t "command: a placeholder is not a reference; it is listed as not checked"
  mk_d; put package.json "$PKG"; put README.md '# R'; base
  put README.md 'Run `npm run <script>` or `bash $SCRIPT`.'
  run_da
  expect_exit 0
  expect_out "not checked: 0 external URL(s) (not fetched per phase), 2 placeholder(s)"

t "command: npm run with no script name lists scripts, and is no reference"
  mk_d; put package.json "$PKG"; put README.md '# R'; base
  put README.md '`npm run`'
  run_da
  expect_exit 0
  expect_out "docs: 0 unresolved"

t "command: bash, sh, python, node and ./ name files; a missing one counts"
  mk_d; put scripts/run.sh 'x'; put tools/gen.py 'x'; put app.js 'x'; put bin/go 'x'; put README.md '# R'; base
  put README.md '```bash
bash scripts/run.sh
sh -e scripts/run.sh
python3 tools/gen.py --flag
node app
./bin/go
bash scripts/gone.sh
python -m tools.gen
node -e "x"
bash -c "echo"
```'
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:7: command scripts/gone.sh — no such file: scripts/gone.sh"
  expect_out "docs: 1 unresolved"

t "command: a cd earlier in the block is a place to look"
  mk_d; put tools/run.sh 'x'; put README.md '# R'; base
  put README.md '```sh
cd tools
bash run.sh
```

`bash run.sh`'
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:6: command run.sh"
  expect_out "docs: 1 unresolved"

t "not covered: no jq when a script reference needs one"
  mk_d; put package.json "$PKG"; put README.md '# R'; base
  put README.md '`npm run build`'
  jqdir=$(bin_dir_of jq) dirs=""
  for c in bash git awk sed sort tr grep head tail mktemp dirname cat xargs rm; do
    d=$(bin_dir_of "$c"); case ":$dirs:" in *":$d:"*) ;; *) dirs="$dirs${dirs:+:}$d" ;; esac
  done
  case ":$dirs:" in
    *":$jqdir:"*) printf 'skip  no jq: jq sits beside bash and git here (%s), so it cannot be left off PATH\n' "$jqdir" ;;
    *)
      OUTPUT=$(PATH="$dirs" bash "$DA" "$D" 2>&1); STATUS=$?
      expect_exit 2
      expect_out "docs: not covered — jq not found" ;;
  esac

# ---------------------------------------------------------------------------
# Version stamps: "Covers ... X.Y.Z" must equal the released version
# ---------------------------------------------------------------------------

PKG2='{"name": "p", "version": "2.0.0"}'

t "stamp: equal to the manifest version is no finding"
  mk_d; put package.json "$PKG2"; put README.md '# R'; base
  put README.md '**Covers:** v2.0.0'
  run_da
  expect_exit 0
  expect_no_out "unresolved:"
  expect_out "docs: 0 unresolved reference(s)"

t "stamp: older than the manifest version is a finding"
  mk_d; put package.json "$PKG2"; put README.md '# R'; base
  put README.md 'Covers release 1.9.0'
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:1: stamp 1.9.0 — the doc says it covers 1.9.0; the project is at 2.0.0"
  expect_out "docs: 1 unresolved"

t "stamp: newer than the manifest version is a finding too"
  mk_d; put package.json "$PKG2"; put README.md '# R'; base
  put README.md 'Covers version 2.1.0'
  run_da
  expect_exit 1
  expect_out "stamp 2.1.0 — the doc says it covers 2.1.0; the project is at 2.0.0"

t "stamp: a prerelease must match whole"
  mk_d; put package.json '{"version": "2.0.0-rc.1"}'; put README.md '# R'; base
  put README.md 'Covers 2.0.0-rc.1
Covers 2.0.0'
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:2: stamp 2.0.0"
  expect_no_out "README.md:1:"

t "stamp: no manifest, a v tag is the released version"
  mk_d; put README.md '# R'; base; gc "$D" tag v3.1.0
  put README.md 'Covers 3.0.0'
  run_da
  expect_exit 1
  expect_out "the project is at 3.1.0 (the newest v* tag)"

t "stamp: with an older base, the base's tag is read at the base, not at HEAD"
  # A tag-only project: the doc was right at the base (v1.0.0), and HEAD carries v1.1.0. The
  # stamp went stale in this change, so it counts. Reading the base's tag at HEAD would make it
  # look already broken at the base and drop it. With the default base (HEAD) the two are one.
  mk_d; put README.md 'Covers 1.0.0'; base; gc "$D" tag v1.0.0
  first=$(git -C "$D" rev-parse HEAD)
  put src/a.py 'x'; gc "$D" add -A && gc "$D" commit -qm change; gc "$D" tag v1.1.0
  run_da --base "$first"
  expect_exit 1
  expect_out "stamp 1.0.0 — the doc says it covers 1.0.0; the project is at 1.1.0 (the newest v* tag) (it resolved at $first)"
  expect_out "not counted: 0 reference(s)"

t "stamp: the manifest wins over an older tag"
  mk_d; put package.json "$PKG2"; put README.md '# R'; base; gc "$D" tag v1.0.0
  put README.md 'Covers 2.0.0'
  run_da
  expect_exit 0

t "stamp: a stamp with no manifest version and no tag is not covered, never a pass"
  mk_d; put README.md '# R'; base
  put README.md 'Covers 1.0.0'
  run_da
  expect_exit 2
  expect_out "docs: not covered — README.md says it covers 1.0.0, but the released version is unknown"

t "stamp: no stamp and no version is not a problem"
  mk_d; put README.md '# R'; base
  put README.md 'Nothing about versions here.'
  run_da
  expect_exit 0
  expect_out "docs: 0 unresolved"

t "stamp: two manifests that disagree leave no version"
  mk_d; put package.json "$PKG2"; put pyproject.toml '[project]
name = "p"
version = "2.5.0"'; put README.md '# R'; base
  put README.md 'Covers 2.0.0'
  run_da
  expect_exit 2
  expect_out "unreadable or its files disagree"

t "stamp: pyproject and csproj versions are read"
  mk_d; put pyproject.toml '[project]
name = "p"
version = "4.0.0"'; put README.md '# R'; base
  put README.md 'Covers 4.0.0'
  run_da
  expect_exit 0
  mk_d; put src/App.csproj '<Project><PropertyGroup><Version>5.0.0</Version></PropertyGroup></Project>'; put src/README.md '# R'; base
  put src/README.md 'Covers 4.0.0'
  run_da
  expect_exit 1
  expect_out "the project is at 5.0.0"

t "stamp: a monorepo package's README is held to its own package"
  mk_d; put package.json '{"version": "1.0.0"}'; put packages/a/package.json '{"version": "7.0.0"}'; put packages/a/README.md '# A'; base
  put packages/a/README.md 'Covers 7.0.0'
  run_da
  expect_exit 0
  put packages/a/README.md 'Covers 1.0.0'
  run_da
  expect_exit 1
  expect_out "packages/a/README.md:1: stamp 1.0.0"

t "stamp: a changelog heading, 'since' and 'added in' are not stamps"
  mk_d; put package.json "$PKG2"; put docs/history.md '# H'; base
  put docs/history.md '## [1.0.0] - 2020-01-01
Added in 1.1.0, since 1.2.0.
Covers changes since 1.3.0
Covers 1.0.0 to 1.5.0
Covers up to 1.6.0
Covers 1.0.0..1.7.0
Covers 1.2.3.4'
  run_da
  expect_exit 0
  expect_out "docs: 0 unresolved"

t "stamp: one inside a fenced block is not read"
  mk_d; put package.json "$PKG2"; put README.md '# R'; base
  put README.md '```
Covers 1.0.0
```'
  run_da
  expect_exit 0

t "stamp: a CRLF doc is read"
  mk_d; put package.json "$PKG2"; put README.md '# R'; base
  printf '# R\r\nCovers 1.0.0\r\n' > "$D/README.md"
  run_da
  expect_exit 1
  expect_out "unresolved: README.md:2: stamp 1.0.0"

t "stamp: a change that bumps the manifest makes an untouched doc's stamp stale"
  mk_d; put package.json "$PKG2"; put README.md 'Covers 2.0.0'; base
  put package.json '{"version": "2.1.0"}'
  run_da
  expect_exit 1
  expect_out "stamp 2.0.0 — the doc says it covers 2.0.0; the project is at 2.1.0"
  expect_out "(it resolved at HEAD)"

t "stamp: an untouched doc already stale at the base is not this change's doing"
  mk_d; put package.json "$PKG2"; put README.md 'Covers 1.0.0'; base
  put src/a.py 'x'
  run_da
  expect_exit 0
  expect_out "not counted: 1 reference(s) already broken"

# ---------------------------------------------------------------------------
# Footnotes, nested fences, emoji and non-ASCII names
# ---------------------------------------------------------------------------

t "link: a footnote definition [^1]: text is not a link reference (BUG-310)"
  mk_d; put README.md '# R'; base
  put README.md '# Title

A claim.[^1]

[^1]: Footnote text goes here.

[real]: gone.md'
  run_da
  expect_exit 1
  expect_out "link gone.md"
  expect_no_out "link Footnote"
  expect_out "docs: 1 unresolved"

t "anchor: a heading after a four-backtick block that shows a three-backtick block is still an anchor (BUG-311)"
  mk_d; put README.md '# R'; base
  put README.md '# Title

Markdown about Markdown:

````md
```js
x = 1
```
````

## Real Heading

[ok](#real-heading) [bad](#nope)'
  run_da
  expect_exit 1
  expect_no_out "#real-heading"
  expect_out "anchor #nope"
  expect_out "docs: 1 unresolved"

t "anchor: a fence closes only on its own character, at least as long, with nothing after it (BUG-311)"
  mk_d; put README.md '# R'; base
  put README.md '# Title

```sh
echo hi
~~~
```` not a closer
## Hidden

```

## Shown

[a](#hidden) [b](#shown)'
  run_da
  expect_exit 1
  expect_out "anchor #hidden"
  expect_no_out "#shown"

# anchor_case <heading> <fragment> -- README with that heading and a link to <fragment>.
anchor_case() {
  mk_d; put README.md '# R'; base
  put README.md "# Title

## $1

[x](#$2)"
  run_da
}
for loc in C C.UTF-8; do
  t "anchor: an emoji or non-ASCII punctuation in a heading is dropped, as GitHub does (CR-4, LC_ALL=$loc)"
    export LC_ALL="$loc"
    anchor_case "🚀 Features" "-features"
    expect_exit 0
    anchor_case "Ship it — now" "ship-it--now"
    expect_exit 0
    # shellcheck disable=SC1111  # the curly quotes are the heading under test, not shell quoting
    anchor_case "“Quoted” text…" "quoted-text"
    expect_exit 0
    anchor_case "Café menu" "café-menu"
    expect_exit 0
    anchor_case "Éclair ÜBER" "éclair-über"
    expect_exit 0
    anchor_case "Done ✅" "done-"
    expect_exit 0
    unset LC_ALL
done

t "path: a glob that matched a non-ASCII file name at the base still counts when the file is gone (CR-3)"
  mk_d; put "docs/guía.md" '# G'; put README.md 'See `docs/gu*.md`.'; base
  rm "$D/docs/guía.md"
  run_da
  expect_exit 1
  expect_out "path docs/gu*.md"
  expect_out "not counted: 0 reference(s) already broken at HEAD"

t "command: a script in a non-ASCII workspace folder that resolved at the base still counts when removed (CR-3)"
  mk_d; put "packagé/package.json" '{"scripts":{"lint":"x"}}'; put README.md 'Run `npm run lint -w a`.'; base
  put "packagé/package.json" '{"scripts":{}}'
  run_da
  expect_exit 1
  expect_out "no script 'lint'"
  expect_out "(it resolved at HEAD)"

# ---------------------------------------------------------------------------
# --all: every doc checked whole, no base read (scripts/docs-review-scan.sh calls it)
# ---------------------------------------------------------------------------

# A fixture's line 1, as a variable: a literal path:N in a file reads as a line citation.
L1=1

t "all: a broken reference in a doc nothing changed is counted, and the lines say every doc was checked whole"
  mk_d; put README.md '[gone](gone.md) and [fine](docs/a.md)'; put docs/a.md '# A'; base
  run_da --all
  expect_exit 1
  expect_out "unresolved: README.md:${L1}: link gone.md"
  expect_no_out "(it resolved at"
  expect_out "docs_checked: 2 (all checked whole)"
  expect_out "not counted: 0 reference(s) already broken, in docs this change did not touch"
  expect_out "docs: 1 unresolved reference(s) in 2 doc(s)"

t "all: the same repo without --all counts nothing, because nothing changed (control)"
  mk_d; put README.md '[gone](gone.md)'; put docs/a.md '# A'; base
  run_da
  expect_exit 0
  expect_out "docs: 0 unresolved reference(s) in 2 doc(s)"
  expect_out "not counted: 1 reference(s) already broken at HEAD"

t "all: a repo with nothing broken is 0, exit 0"
  mk_d; put README.md '[fine](docs/a.md)'; put docs/a.md '# A'; base
  run_da --all
  expect_exit 0
  expect_out "docs: 0 unresolved reference(s) in 2 doc(s)"

t "all: it needs no commit, so a repo with only staged files is read"
  mk_d; put README.md '[gone](gone.md)'; gc "$D" add -A
  run_da --all
  expect_exit 1
  expect_out "unresolved: README.md:${L1}: link gone.md"

t "all: --all with --base is a usage error, in either order"
  mk_d; put README.md '# R'; base
  run_da --all --base HEAD
  expect_exit 2
  expect_out "--all takes no --base"
  expect_no_out "docs:"
  run_da --base HEAD --all
  expect_exit 2
  expect_out "--all takes no --base"

t "all: no base is read, so a first segment that only existed at the base is not read as a path"
  mk_d; put build.sh 'x'; put README.md 'See `build.sh/run`.'; base
  rm "$D/build.sh"; put README.md 'See `build.sh/run` (edited, so the doc is checked whole).'
  run_da
  expect_exit 1
  expect_out "path build.sh/run"
  run_da --all
  expect_exit 0
  expect_no_out "path build.sh/run"

t "all: the scope is the same as without it (README, CONTRIBUTING, docs/), so CHANGELOG, ROADMAP and CLAUDE.md are not read"
  mk_d
  put README.md '# R'; put CLAUDE.md '[gone](gone.md)'; put CHANGELOG.md '[gone](gone.md)'
  put ROADMAP.md '[gone](gone.md)'; put notes.md '[gone](gone.md)'; put .sparkle/a.md '[gone](gone.md)'
  base
  run_da --all
  expect_exit 0
  expect_out "docs_checked: 1 (all checked whole)"
  expect_out "docs: 0 unresolved reference(s) in 1 doc(s)"

t "all: a repo with no doc in scope is skipped, as without --all"
  mk_d; put notes.md '[x](gone.md)'; base
  run_da --all
  expect_exit 0
  expect_out "docs: skipped"
