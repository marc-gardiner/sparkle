#!/usr/bin/env bash
# documentation-accuracy's reading: how many references in the project's docs do not resolve,
# after this change (ROADMAP.md Phase 87 Wave 4; docs/quality-programme-design.md § Documentation accuracy, read from the docs). The
# project-side twin of scripts/reference-guard.sh, which checks Sparkle's own prose.
#
# THE DOCS. Markdown (.md, .markdown) the repo tracks or would track (untracked, not ignored):
#   - a README or CONTRIBUTING file in any directory (a monorepo's packages have their own)
#   - every Markdown file under a top-level docs/ or doc/ directory: the project's guides
# Left out: .sparkle/ (Sparkle's own task files and roadmap name planned and finished paths by
# design), anything under a node_modules/ or vendor/ directory (someone else's docs), and every
# other Markdown file. CLAUDE.md is left out on purpose: Sparkle's template writes it, and it
# names plugin paths (${CLAUDE_PLUGIN_ROOT}/...) and placeholders that are not in the project.
# CHANGELOG and ROADMAP files, at the root or under docs/, are left out as reference-guard leaves
# Sparkle's out: naming paths that are gone or not built yet is their job.
#
# THE PHASE. What changed between <base> (default HEAD) and the working tree, tracked or
# untracked, as scripts/quality-evidence.sh reads a phase before it is committed:
#   - a doc the change added or edited is checked whole: every reference in it must resolve
#   - a doc the change did not touch is checked only for the references the change broke: one
#     that does not resolve now and did at <base>. That is how a doc goes stale: a file it
#     names is deleted or renamed (the old path is gone either way), a heading
#     it links to is reworded, a package.json script it names is removed. A reference that was
#     already broken at <base> is not this change's doing; it is counted on a `not counted:`
#     line and not in the reading.
#
# THE REFERENCES. Read outside fenced code blocks unless said otherwise.
#   link     a Markdown link or image target, [t](x) or ![a](x), or a reference definition
#            [id]: x. Relative to the doc's own directory; a leading / is relative to the repo
#            root, as GitHub resolves it ("Links starting with / will be relative to the
#            repository root",
#            https://docs.github.com/en/get-started/writing-on-github/getting-started-with-writing-and-formatting-on-github/basic-writing-and-formatting-syntax#relative-links).
#            A query (?x) is dropped and %XX is decoded.
#   anchor   the #fragment of a link to a Markdown file (or to the doc itself). It must equal
#            a heading's anchor or an HTML id= / name= in that file. Heading anchors follow
#            GitHub's rule on the same page (#section-links): lower case, spaces to hyphens,
#            other punctuation removed, markup removed, and a duplicate heading gets -1, -2...
#            The fragment is compared exactly, after %XX decoding. A fragment on a link to any
#            other kind of file (src/a.py#L10) is not checked; its path is.
#   path     an inline code span that is one path: no spaces, only letters, digits and
#            . _ - @ + * /, at least one /, not starting with / or ~. Relative to the repo root
#            or to the doc's directory, either. A trailing :<line> or #L<line> is dropped, and a
#            * matches as a glob. A span that starts ./ or ../ is always a path; any other
#            counts only when its first segment exists, now or at <base>, at the repo root or
#            beside the doc. So `text/html` or `origin/main` is not read as a path, and a
#            typo in a path's first segment is not caught.
#   command  in an inline code span with a space in it, or on a line of a fenced block tagged
#            bash, sh, shell, console, zsh, terminal or nothing. A line is split at && || ; and |, a leading
#            $ % or > prompt and VAR=value assignments are dropped, and a `cd <dir>` earlier on
#            the line (or in the block) adds <dir> as a place to look. The shapes:
#              npm run <script>, npm run-script <script>   a key of "scripts" in a package.json
#                ("This runs an arbitrary command from a package's "scripts" object",
#                https://docs.npmjs.com/cli/v10/commands/npm-run-script)
#              pnpm run <script>, pnpm run-script <script>  the same ("Runs a script defined in
#                the package's manifest file", https://pnpm.io/cli/run)
#                The package.json is the doc's directory's, or a parent's up to the root, or a
#                cd target's. With a workspace option (-w, --workspace, --workspaces, -ws,
#                --prefix, -C, --dir, --filter, -F, -r, --recursive) any package.json in the
#                repo will do. `npm run` with no script name lists scripts: not a reference.
#              bash <file>, sh <file>   the first argument after options is "the name of a file
#                containing shell commands"
#                (https://www.gnu.org/software/bash/manual/html_node/Invoking-Bash.html);
#                `-c` means no file
#              python <file>, python3 <file>   "a filesystem path (absolute or relative)
#                referring to either a Python file, a directory containing a __main__.py file,
#                or a zipfile" (https://docs.python.org/3/using/cmdline.html); -m and -c mean
#                no file
#              node <file>   the program entry point, "resolved as a relative path from the
#                current working directory" and then as require() would
#                (https://nodejs.org/api/cli.html#program-entry-point); -e, --eval, -p and
#                --print mean no file. The file, or it with .js, .mjs or .cjs added, will do
#              ./<file>, ../<file>   a command name with a slash runs that file
#                (https://pubs.opengroup.org/onlinepubs/9799919799/utilities/V3_chap02.html,
#                2.9.1.4)
#            A file is looked for at the repo root, beside the doc, and under each cd target.
#
#   stamp    a version stamp: the word `Covers`, up to 12 characters of markup or punctuation, up to
#            two words (version, release, the project's name), then x.y.z, a v before it and a
#            -prerelease after it allowed: `**Covers:** v1.2.3`, `Covers release 1.2.3`. Only that
#            word marks one, so a changelog's `## [1.2.3]` heading, "since 1.2.3" and "added in
#            1.2.3" are history, not stamps (as scripts/version-stamp-check.sh reads Sparkle's own,
#            Phase 94; its pattern names Sparkle, a project's does not, so the two do not share
#            one). A range or a bound ("Covers 1.0.0 to 2.0.0", "Covers up to 2.0.0", 1.0.0..2.0.0)
#            and a four-part number (1.2.3.4) are not read as stamps. A stamp must EQUAL the
#            released version: an older one is stale, and a newer one is as wrong (the doc
#            describes something that is not released). The released version is the NEAREST
#            manifest's, looking in the doc's directory and then each one above it to the root: a
#            package.json "version", a pyproject.toml [project] or [tool.poetry] version, a
#            <Version> in a *.csproj or Directory.Build.props (so a monorepo package's README is
#            held to its own package). Manifest first, because the bump and the doc edit land in
#            the same change; a tag is made after the merge, so a stamp written for the release
#            under way would read as newer than the tag. No manifest anywhere: the newest
#            v<x.y.z> tag reachable from HEAD (from <base> when reading the base). Two manifests
#            in one directory that disagree, or one that cannot be parsed, leave no version.
#            Docs: git describe, https://git-scm.com/docs/git-describe; package.json "version",
#            https://docs.npmjs.com/cli/v10/configuring-npm/package-json#version; pyproject
#            [project] version, https://packaging.python.org/en/latest/specifications/pyproject-toml/#version;
#            MSBuild Version, https://learn.microsoft.com/en-us/dotnet/core/project-sdk/msbuild-props (its package-properties example sets <Version>)
#
# NOT COVERED, and why:
#   - External URLs (http:, https:, mailto:, any scheme, //host). Fetching them per phase is
#     slow, flaky and needs the network. They are counted on the `not checked:` line, never as
#     resolved and never as unresolved.
#   - yarn run and bun run: both fall back to something other than a package.json script when
#     no script matches (a binary, https://yarnpkg.com/cli/run; a file, a binary or a system
#     command, https://bun.com/docs/cli/run), so a missing script is not a broken reference.
#   - npm test, npm start, make targets, dotnet run, and any other command shape.
#   - A placeholder (<x>, $X, ${X}, {x}, ~) in a command's argument: a template, not a name. It
#     is counted on the `not checked:` line.
#   - Paths in fenced code blocks (trees, sample output); commands there are read.
#   - Bare URLs, autolinks and HTML href/src attributes.
#   - Whether the prose still describes what the code does. That is a model's judgment: the
#     documentation-accuracy lens (context/lenses/documentation-accuracy.md).
#
# FAIL CLOSED. Nothing it could not check counts as resolved:
#   - A link target it cannot classify counts as unresolved, kind `unclassified`: a template
#     ({{ x }}, <x>, $X), a machine path (C:/x), or a path that climbs out of the repo.
#   - A package.json that is there and cannot be parsed resolves no script: the reference
#     counts, and says so.
#   - A doc in scope it cannot read, git failing, a <base> that is not a commit, or no jq when
#     a script reference needs one: no reading at all, `docs: not covered — <why>`, exit 2.
#   - A stamp it cannot judge: there is one and no released version (no manifest version, no
#     tag, or an unreadable or disagreeing manifest): no reading at all, exit 2. A project with
#     no stamp and no version is not affected: nothing is wrong, and nothing was asked.
#
# Usage:
#   doc-accuracy.sh [--base <rev>] <repo>
#     The last line is one of:
#       docs: <N> unresolved reference(s) in <D> doc(s)   exit 0 when N is 0, else 1
#       docs: skipped — <why>                             exit 0 (no doc in scope in the repo)
#       docs: not covered — <why>                         exit 2
#     Above it, one `unresolved: <doc>:<line>: <kind> <ref> — <why>` line per reference that
#     counts, and the `docs_checked:`, `not checked:` and `not counted:` lines.
#     --base: the commit the change is measured from. scripts/quality-evidence.sh leaves it
#     out (HEAD: the phase is not committed yet); a per-PR run passes the PR's base.
#   doc-accuracy.sh --all <repo>
#     --all: every doc in scope is checked whole, as if the change had touched it; no base is
#     read, so a repository with no commit works. The scope and the reference kinds do not
#     change (README, CONTRIBUTING and docs/ only). `docs_checked:` reads
#     `docs_checked: <N> (all checked whole)` and `not counted:` reads
#     `not counted: 0 reference(s) already broken, in docs this change did not touch`.
#     --all with --base is a usage error: there is no base to read. scripts/docs-review-scan.sh
#     calls this mode, so the scan has no second reference parser.
#
# There is deliberately NO override flag, per scripts/commit-guard.sh.
# Exit 2 on a usage error too, with no `docs:` line.

set -uo pipefail

# The fence rule (scripts/lib/md-fence.awk) is joined in front of both awk programs below.
FENCE_AWK=$(cat "$(dirname "${BASH_SOURCE[0]}")/lib/md-fence.awk")$'\n'

die() { printf 'doc-accuracy: %s\n' "$1" >&2; exit 2; }
nc() { printf 'docs: not covered — %s\n' "$1"; exit 2; }

[ "${BASH_VERSINFO[0]:-0}" -ge 4 ] || die "needs bash 4 or later (this is bash ${BASH_VERSION:-unknown})"

USAGE="usage: doc-accuracy.sh [--base <rev> | --all] <repo>"
BASE=HEAD ROOT="" ALL=0 BASE_SET=0
while [ $# -gt 0 ]; do
  case "$1" in
    --base) [ $# -ge 2 ] && [ -n "$2" ] || die "--base takes a commit"; BASE="$2"; BASE_SET=1; shift 2 ;;
    --all) ALL=1; shift ;;
    -*) die "unknown flag '$1' — the flags are --base and --all; there is no override" ;;
    *) [ -z "$ROOT" ] || die "one repo only — $USAGE"; ROOT="$1"; shift ;;
  esac
done
[ "$ALL" = 0 ] || [ "$BASE_SET" = 0 ] || die "--all takes no --base"
[ -n "$ROOT" ] || die "$USAGE"
[ -d "$ROOT" ] || die "not a directory: $ROOT"
ROOT=$(git -C "$ROOT" rev-parse --show-toplevel 2>/dev/null) || nc "not a git repository: $ROOT"
# --all reads no base: every doc is checked whole, so a repository with no commit will do.
BASE_ID=""
if [ "$ALL" = 0 ]; then
  BASE_ID=$(git -C "$ROOT" rev-parse --verify -q "$BASE^{commit}" 2>/dev/null) ||
    nc "the base '$BASE' is not a commit in this repository"
fi

# --- the docs ---------------------------------------------------------------------------
in_scope() {
  local p="$1" lc
  case "/$p" in */.sparkle/*|*/node_modules/*|*/vendor/*) return 1 ;; esac
  lc="${p##*/}"; lc="${lc,,}"
  case "$lc" in *.md|*.markdown) ;; *) return 1 ;; esac
  case "$lc" in readme.md|readme.markdown|contributing.md|contributing.markdown) return 0 ;; esac
  case "$lc" in changelog.md|changelog.markdown|roadmap.md|roadmap.markdown) return 1 ;; esac
  case "$p" in docs/*|doc/*) return 0 ;; esac
  return 1
}

LIST=$(mktemp "${TMPDIR:-/tmp}/doc-accuracy.XXXXXX") || die "cannot make a temp file"
trap 'rm -f "$LIST" "$LIST".*' EXIT
{ git -C "$ROOT" ls-files -z --cached && git -C "$ROOT" ls-files -z --others --exclude-standard; } > "$LIST.all" ||
  nc "git ls-files failed in $ROOT"
if [ "$ALL" = 0 ]; then
  { git -C "$ROOT" diff -z --name-only --no-renames "$BASE_ID" && git -C "$ROOT" ls-files -z --others --exclude-standard; } > "$LIST.changed" ||
    nc "git diff against $BASE failed in $ROOT"
else
  : > "$LIST.changed"
fi

DOCS=()
declare -A CHANGED=() SEEN_DOC=()
while IFS= read -r -d '' f; do
  [ -n "$f" ] && CHANGED[$f]=1
done < "$LIST.changed"
while IFS= read -r -d '' f; do
  [ -n "$f" ] && [ -z "${SEEN_DOC[$f]+x}" ] || continue
  SEEN_DOC[$f]=1
  if in_scope "$f" && [ -f "$ROOT/$f" ]; then
    DOCS+=("$f")
    [ "$ALL" = 1 ] && CHANGED[$f]=1   # --all: every doc is checked whole, as if the change touched it
  fi
done < "$LIST.all"

if [ "${#DOCS[@]}" -eq 0 ]; then
  echo "docs: skipped — no README, CONTRIBUTING or docs/ Markdown in the repo"
  exit 0
fi
for f in "${DOCS[@]}"; do
  [ -r "$ROOT/$f" ] || nc "could not read $f"
done

# --- extraction: one awk pass over every doc --------------------------------------------
# Records, fields split by \037 (a tab is IFS white space: read would merge two empty fields):
#   <doc> <line> <kind> <ref> <cd> <extra>
#   L  a link target, raw          P  a code-span path
#   S  a package script (extra: npm or pnpm, then `any` for a workspace option)
#   F  a command's file (extra: sh, python, node or exec)
#   X  a placeholder in a command (not checked)
#   V  a version stamp (ref: the version it names)
# shellcheck disable=SC2016  # an awk program, not a shell string
EXTRACT_AWK='
function emit(kind, ref, cd, extra) { printf "%s\037%d\037%s\037%s\037%s\037%s\n", FILENAME, FNR, kind, ref, cd, extra }
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function unq(s) { if (s ~ /^".*"$/ || s ~ /^\047.*\047$/) s = substr(s, 2, length(s) - 2); return s }
function placeholder(s) { return (s ~ /[<>${}~]/ || s ~ /^\//) }
function indent(s) { return match(s, /[^ ]/) ? RSTART - 1 : length(s) }
function links(s,   i, j, t) {
  while ((i = index(s, "](")) > 0) {
    s = substr(s, i + 2)
    if (substr(s, 1, 1) == "<") {
      j = index(s, ">"); if (!j) return
      t = substr(s, 2, j - 2); s = substr(s, j + 1)
    } else {
      match(s, /^[^ \t)]*/); t = substr(s, 1, RLENGTH); s = substr(s, RLENGTH + 1)
    }
    if (t != "") emit("L", t, "", "")
  }
}
# One command segment. Sets CD on `cd <dir>`; returns 1 when it emitted a command reference.
function seg(s,   n, a, i, w, k, name, any, tool, file, skipnext) {
  s = trim(s); sub(/^[$%>][ \t]+/, "", s)
  n = split(s, a, /[ \t]+/)
  i = 1; while (i <= n && a[i] ~ /^[A-Za-z_][A-Za-z0-9_]*=/) i++
  if (i > n) return 0
  w = unq(a[i])
  if (w == "cd") { CD = (i + 1 <= n && !placeholder(unq(a[i + 1]))) ? unq(a[i + 1]) : ""; return 0 }
  if ((w == "npm" || w == "pnpm") && (a[i + 1] == "run" || a[i + 1] == "run-script")) {
    name = ""; any = ""
    for (k = i + 2; k <= n; k++) {
      if (a[k] == "--") break
      if (a[k] ~ /^-/) {
        if (a[k] ~ /^(-w|--workspace|-C|--dir|--prefix|--filter|-F)$/) { any = "any"; k++; continue }
        if (a[k] ~ /^(--workspace=|--dir=|--prefix=|--filter=)/ || a[k] ~ /^(-ws|--workspaces|-r|--recursive)$/) any = "any"
        continue
      }
      if (name == "") name = unq(a[k])
    }
    if (name == "") return 0
    if (placeholder(name)) { emit("X", name, "", ""); return 1 }
    emit("S", name, CD, w (any != "" ? " any" : "")); return 1
  }
  tool = ""
  if (w == "bash" || w == "sh") tool = "sh"
  else if (w == "python" || w == "python3") tool = "python"
  else if (w == "node") tool = "node"
  else if (w ~ /^\.\.?\//) { file = w; tool = "exec" }
  if (tool == "") return 0
  if (tool != "exec") {
    file = ""
    for (k = i + 1; k <= n; k++) {
      if (a[k] == "--") { file = (k + 1 <= n) ? unq(a[k + 1]) : ""; break }
      if (a[k] ~ /^-/) {
        if (tool == "sh" && a[k] ~ /^-[a-z]*c/) return 0
        if (tool == "python" && a[k] ~ /^-(m|c)/) return 0
        if (tool == "node" && a[k] ~ /^(-e|--eval|-p|--print)/) return 0
        if (tool == "python" && a[k] ~ /^-(W|X)$/) k++
        if (tool == "node" && a[k] ~ /^(-r|--require|--import|--loader|--experimental-loader)$/) k++
        continue
      }
      file = unq(a[k]); break
    }
    if (file == "") return 0
  }
  if (placeholder(file)) { emit("X", file, "", ""); return 1 }
  emit("F", file, CD, tool); return 1
}
# A version stamp: "Covers", up to 12 characters of markup or punctuation, up to two words
# (version, release, the project name), then x.y.z (an optional v before it, an optional
# -prerelease after it). Emits V with the version, v dropped. Not a stamp: a range or a bound
# (a "to", "through", "since" ... word before it; " to ", "..", "-<digit>" after it), and a
# four-part number (1.2.3.4), which is not read at all.
function stamps(s,   i, rest, k, ok, m, after, word) {
  while ((i = index(s, "Covers")) > 0) {
    rest = substr(s, i + 6); s = rest
    match(rest, /^[^A-Za-z0-9]*/)
    if (RLENGTH > 12) continue
    rest = substr(rest, RLENGTH + 1)
    ok = 0
    for (k = 0; k <= 2; k++) {
      if (match(rest, /^v?[0-9]+\.[0-9]+\.[0-9]+/)) { ok = 1; break }
      if (!match(rest, /^[A-Za-z][A-Za-z0-9_.-]*[ \t]+/)) break
      word = tolower(substr(rest, 1, RLENGTH)); sub(/[ \t]+$/, "", word)
      if (word ~ /^(to|through|from|since|until|before|after|prior|and|or|between|up|below|above|under|over)$/) { ok = -1; break }
      rest = substr(rest, RLENGTH + 1)
    }
    if (ok != 1) continue
    m = substr(rest, 1, RLENGTH); after = substr(rest, RLENGTH + 1)
    if (after ~ /^\.[0-9]/) continue
    if (match(after, /^-[A-Za-z][0-9A-Za-z.]*/)) { m = m substr(after, 1, RLENGTH); after = substr(after, RLENGTH + 1) }
    if (after ~ /^-[0-9]/ || after ~ /^\.\./ || after ~ /^[ \t]+(to|through)[ \t]/) continue
    sub(/^v/, "", m)
    emit("V", m, "", "")
  }
}
# Every command segment on a line; 1 when any was a command reference.
function commands(s,   n, parts, i, got) {
  gsub(/&&|\|\||;|\|/, "\n", s)
  n = split(s, parts, "\n"); got = 0
  for (i = 1; i <= n; i++) if (seg(parts[i])) got = 1
  return got
}
function span(s,   p) {
  s = trim(s)
  CD = ""
  # A span with a space is a command line; one without is a path or nothing.
  if (s ~ /[ \t]/) { commands(s); return }
  # A trailing :<line> or #L<line> comes off first, then the rest must be one path.
  p = s
  sub(/#L[0-9].*$/, "", p)
  sub(/:[0-9]+(-[0-9]+)?(:[0-9]+)?$/, "", p)
  if (p !~ /^[A-Za-z0-9._@+*\/-]+$/ || index(p, "/") == 0 || p ~ /^\// || index(p, "//")) return
  emit("P", p, "", "")
}
FNR == 1 { infence = 0; shell = 0 }
{ sub(/\r$/, ""); line = $0 }
infence {
  if (fence_closes(line, 3)) { infence = 0; next }
  if (shell) commands(line)
  next
}
{
  t = line; sub(/^ */, "", t)
  if (fence_opens(line, 3)) {
    lang = tolower(trim(finfo)); sub(/[ \t{].*$/, "", lang)
    infence = 1; CD = ""
    shell = (lang == "" || lang == "bash" || lang == "sh" || lang == "shell" || lang == "console" || lang == "zsh" || lang == "terminal")
    next
  }
}
# A reference definition: [id]: target. A footnote definition, [^id]: text, is not one.
indent(line) < 4 && match(t, /^\[[^]^][^]]*\]:[ \t]*/) {
  r = substr(t, RLENGTH + 1)
  if (substr(r, 1, 1) == "<") { j = index(r, ">"); if (j) emit("L", substr(r, 2, j - 2), "", "") }
  else { match(r, /^[^ \t]*/); if (RLENGTH > 0) emit("L", substr(r, 1, RLENGTH), "", "") }
  next
}
{
  # Code spans: split on backticks; even pieces are inside a span when a later backtick closes it.
  n = split(line, piece, "`"); outside = ""
  for (k = 1; k <= n; k++) {
    if (k % 2 == 0 && k < n) { if (piece[k] != "") span(piece[k]) }
    else outside = outside piece[k] " "
  }
  links(outside)
  stamps(outside)
}
'

# shellcheck disable=SC2016  # an awk program, not a shell string
ANCHOR_AWK='
function trim(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
function indent(s) { return match(s, /[^ ]/) ? RSTART - 1 : length(s) }
# GitHub drops punctuation, symbols and emoji from a heading anchor, whatever their script, and
# keeps letters and digits. This program runs under LC_ALL=C so it reads bytes the same way on
# every awk; it decodes UTF-8 itself.
function lowercp(cp) {
  if ((cp >= 192 && cp <= 222 && cp != 215) || (cp >= 913 && cp <= 929) || (cp >= 931 && cp <= 939) || (cp >= 1040 && cp <= 1071)) return cp + 32
  if (cp >= 1024 && cp <= 1039) return cp + 80
  return cp
}
function dropcp(cp) {
  if (cp < 192) return (cp != 170 && cp != 181 && cp != 186)
  if (cp == 215 || cp == 247) return 1
  return ((cp >= 8192 && cp <= 8303) || (cp >= 8352 && cp <= 8399) || (cp >= 8448 && cp <= 8527) ||
          (cp >= 8592 && cp <= 9215) || (cp >= 9472 && cp <= 10175) || (cp >= 10496 && cp <= 11263) ||
          (cp >= 11776 && cp <= 11903) || (cp >= 12288 && cp <= 12292) || (cp >= 12296 && cp <= 12351) ||
          (cp >= 65024 && cp <= 65039) || (cp >= 65072 && cp <= 65135) || (cp >= 65280 && cp <= 65295) ||
          (cp >= 65306 && cp <= 65312) || (cp >= 65339 && cp <= 65344) || (cp >= 65371 && cp <= 65381) ||
          (cp >= 65520 && cp <= 65535) || (cp >= 126976 && cp <= 131071) || (cp >= 917504 && cp <= 917631))
}
function encode(cp) { return CHR[192 + int(cp / 64)] CHR[128 + cp % 64] }
function slug(h,   P, out, i, n, c, b, k, j, cp, seq, ok, t) {
  while (match(h, /\[[^]]*\]\([^)]*\)/)) {
    t = substr(h, RSTART, RLENGTH); sub(/\]\(.*$/, "", t); t = substr(t, 2)
    h = substr(h, 1, RSTART - 1) t substr(h, RSTART + RLENGTH)
  }
  gsub(/<[^>]*>/, "", h)
  h = trim(h)   # tolower runs per ASCII byte below: some awks lower-case high bytes by code page
  P = "!\"#$%&\047()*+,./:;<=>?@[\\]^`{|}~"
  out = ""; n = length(h)
  for (i = 1; i <= n; i++) {
    c = substr(h, i, 1)
    if (c == " ") { out = out "-"; continue }
    if (c == "\t" || index(P, c)) continue
    b = ORD[c]
    if (b < 192) { out = out ((b < 128) ? tolower(c) : c); continue }
    k = (b >= 240) ? 4 : (b >= 224) ? 3 : 2
    seq = substr(h, i, k)
    cp = b - ((k == 2) ? 192 : (k == 3) ? 224 : 240); ok = (length(seq) == k)
    for (j = 2; ok && j <= k; j++) { b = ORD[substr(seq, j, 1)]; if (b < 128 || b > 191) ok = 0; else cp = cp * 64 + b - 128 }
    if (!ok) { out = out c; continue }
    i += k - 1
    if (dropcp(cp)) continue
    cp = lowercp(cp)
    out = out ((k == 2) ? encode(cp) : seq)
  }
  if (seen[out]++) out = out "-" (seen[out] - 1)
  print out
}
BEGIN { for (i = 1; i < 256; i++) { CHR[i] = sprintf("%c", i); ORD[CHR[i]] = i } }
{ sub(/\r$/, ""); line = $0; t = line; sub(/^ */, "", t) }
infence { if (fence_closes(line, 3)) infence = 0; next }
fence_opens(line, 3) { infence = 1; prev = ""; next }
{
  s = line
  while (match(s, /(id|name)="[^"]+"/)) {
    v = substr(s, RSTART, RLENGTH); sub(/^[a-z]+="/, "", v); sub(/"$/, "", v); print v
    s = substr(s, RSTART + RLENGTH)
  }
}
indent(line) < 4 && t ~ /^#+([ \t]|$)/ && match(t, /^#+/) && RLENGTH <= 6 {
  h = substr(t, RLENGTH + 1); h = trim(h); sub(/[ \t]+#+$/, "", h); if (h ~ /^#+$/) h = ""
  slug(h); prev = ""; next
}
prev != "" && indent(line) < 4 && (t ~ /^=+[ \t]*$/ || t ~ /^-+[ \t]*$/) { slug(prev); prev = ""; next }
{ prev = (t == "" || t ~ /^([-*+>|#]|[0-9]+[.)])/ || indent(line) >= 4) ? "" : line }
'

( cd "$ROOT" && printf '%s\0' "${DOCS[@]}" | xargs -0 awk "$FENCE_AWK$EXTRACT_AWK" ) > "$LIST.refs" ||
  nc "the docs could not be read (awk failed)"

# --- resolving ----------------------------------------------------------------------------
# norm_path <path relative to the root, may hold . and ..> -- NP, the clean path ("" is the
# root); 1 when it climbs out of the repo.
norm_path() {
  local part out=() IFS=/
  local -a parts
  read -ra parts <<< "$1"
  for part in "${parts[@]}"; do
    case "$part" in
      ''|.) ;;
      ..) [ "${#out[@]}" -gt 0 ] || return 1; out=("${out[@]:0:${#out[@]}-1}") ;;
      *) out+=("$part") ;;
    esac
  done
  NP="${out[*]}"
  return 0
}

BASE_LIST_READ=0
BASE_FILES=()
# exists_at <now|base> <clean path> -- the path (file or directory, or a glob's match) is there.
exists_at() {
  local where="$1" p="$2" f
  [ "$ALL" = 1 ] && [ "$where" = base ] && return 1   # --all reads no base
  if [[ "$p" == *'*'* ]]; then
    if [ "$where" = now ]; then
      ( cd "$ROOT" || exit 1; shopt -s nullglob; # shellcheck disable=SC2206
        m=($p); [ ${#m[@]} -gt 0 ] ); return
    fi
    if [ "$BASE_LIST_READ" = 0 ]; then
      BASE_LIST_READ=1
      while IFS= read -r f; do BASE_FILES+=("$f"); done < <(git -C "$ROOT" -c core.quotepath=off ls-tree -r --name-only "$BASE_ID" 2>/dev/null)
    fi
    for f in "${BASE_FILES[@]+"${BASE_FILES[@]}"}"; do
      # shellcheck disable=SC2053  # the pattern is the point
      [[ "$f" == $p ]] && return 0
    done
    return 1
  fi
  if [ "$where" = now ]; then [ -e "$ROOT/$p" ]; return; fi
  git -C "$ROOT" cat-file -e "$BASE_ID:$p" 2>/dev/null
}
is_file_at() {
  if [ "$1" = now ]; then [ -f "$ROOT/$2" ]; return; fi
  [ "$(git -C "$ROOT" cat-file -t "$BASE_ID:$2" 2>/dev/null)" = blob ]
}
read_at() {
  if [ "$1" = now ]; then cat "$ROOT/$2"; return; fi
  git -C "$ROOT" show "$BASE_ID:$2"
}

declare -A ANCHORS=()
# has_anchor <now|base> <markdown file> <fragment>
has_anchor() {
  local key="$1:$2"
  if [ -z "${ANCHORS[$key]+x}" ]; then
    ANCHORS[$key]=$'\n'"$(read_at "$1" "$2" 2>/dev/null | LC_ALL=C awk "$FENCE_AWK$ANCHOR_AWK")"$'\n'
  fi
  [[ "${ANCHORS[$key]}" == *$'\n'"$3"$'\n'* ]]
}

decode() { printf '%b' "${1//%/\\x}"; }

# Each resolver returns 0 resolved, 1 unresolved (WHY, KIND), 2 not checked (a URL or a
# placeholder), 3 not a reference (a span that is not a path).
WHY="" KIND=""
TEMPLATE_RE='[{}<>$ ]'
resolve_link() { # <where> <doc> <raw target>
  local where="$1" doc="$2" t="$3" frag="" p dir target
  KIND="link"
  case "$t" in '<'*'>') t="${t#<}"; t="${t%>}" ;; esac
  if [[ "$t" =~ ^[A-Za-z][A-Za-z0-9+.-]+: ]] || [[ "$t" == //* ]]; then return 2; fi
  if [[ "$t" =~ ^[A-Za-z]: ]]; then KIND=unclassified; WHY="a machine path, not a path in the repository"; return 1; fi
  if [[ "$t" =~ $TEMPLATE_RE ]]; then KIND=unclassified; WHY="a template or placeholder, not a path"; return 1; fi
  if [[ "$t" == *'#'* ]]; then frag="${t#*#}"; t="${t%%#*}"; fi
  p="${t%%\?*}"; p=$(decode "$p")
  dir="${doc%/*}"; [ "$dir" = "$doc" ] && dir=""
  if [ -z "$p" ]; then target="$doc"
  else
    if [[ "$p" == /* ]]; then norm_path "${p#/}" || { KIND=unclassified; WHY="climbs out of the repository"; return 1; }
    else norm_path "$dir/$p" || { KIND=unclassified; WHY="climbs out of the repository"; return 1; }
    fi
    target="$NP"
    exists_at "$where" "$target" || { WHY="no such file or directory: ${target:-.}"; return 1; }
  fi
  if [ -n "$frag" ]; then
    case "${target,,}" in *.md|*.markdown) ;; *) return 0 ;; esac
    is_file_at "$where" "$target" || return 0
    frag=$(decode "$frag")
    has_anchor "$where" "$target" "$frag" || { KIND=anchor; WHY="no heading or id '$frag' in $target"; return 1; }
  fi
  return 0
}

resolve_path() { # <where> <doc> <span path>
  local where="$1" doc="$2" p="$3" dir first c ok=1
  KIND="path"
  dir="${doc%/*}"; [ "$dir" = "$doc" ] && dir=""
  case "$p" in
    ./*|../*) ;;
    *)
      # Only a span whose first segment is there (now or at the base, at the root or beside the
      # doc) is read as a path.
      first="${p%%/*}"
      for c in "$first" ${dir:+"$dir/$first"}; do
        if exists_at now "$c" || exists_at base "$c"; then ok=0; break; fi
      done
      [ "$ok" = 0 ] || return 3 ;;
  esac
  for c in "$p" ${dir:+"$dir/$p"}; do
    case "$p" in ./*|../*) [ "$c" = "$p" ] && [ -n "$dir" ] && continue ;; esac
    norm_path "$c" || continue
    exists_at "$where" "$NP" && return 0
  done
  WHY="no such file or directory"
  return 1
}

# places <doc> <cd> -- PLACES: the directories a command's file may be relative to, each once.
places() {
  local doc="$1" cd="$2" dir b c p
  PLACES=()
  dir="${doc%/*}"; [ "$dir" = "$doc" ] && dir=""
  for b in "$dir" ""; do
    for c in "$b" ${cd:+"$b/$cd"}; do
      norm_path "$c" || continue
      for p in "${PLACES[@]+"${PLACES[@]}"}"; do [ "$p" = "$NP" ] && continue 2; done
      PLACES+=("$NP")
    done
  done
}

resolve_file() { # <where> <doc> <file> <cd> <tool>
  local where="$1" doc="$2" f="$3" cd="$4" tool="$5" b ext
  KIND="command"
  places "$doc" "$cd"
  for b in "${PLACES[@]}"; do
    norm_path "$b/$f" || continue
    exists_at "$where" "$NP" && return 0
    if [ "$tool" = node ]; then
      for ext in .js .mjs .cjs; do exists_at "$where" "$NP$ext" && return 0; done
    fi
  done
  WHY="no such file: $f"
  return 1
}

JQ_OK=""
declare -A SCRIPTS=()
# pkg_scripts <where> <package.json path> -- PK: its script names, one per line between
# newlines; 1 when it is not there, 2 when it cannot be parsed.
pkg_scripts() {
  local key="$1:$2" out
  if [ -z "${SCRIPTS[$key]+x}" ]; then
    if ! is_file_at "$1" "$2"; then SCRIPTS[$key]=$'\001'
    elif out=$(read_at "$1" "$2" 2>/dev/null | jq -r '(.scripts // {}) | keys[]' 2>/dev/null); then
      SCRIPTS[$key]=$'\n'"$(printf '%s' "$out" | tr -d '\r')"$'\n'
    else SCRIPTS[$key]=$'\002'
    fi
  fi
  PK="${SCRIPTS[$key]}"
  [ "$PK" = $'\001' ] && return 1
  [ "$PK" = $'\002' ] && return 2
  return 0
}
ALL_PKGS_READ=()
declare -A ALL_PKGS_DONE=()
resolve_script() { # <where> <doc> <name> <cd> <npm|pnpm [any]>
  local where="$1" doc="$2" name="$3" cd="$4" extra="$5" b d pkg rc looked="" bad="" seen=$'\n'
  local -a pkgs=()
  KIND="command"
  if [ -z "$JQ_OK" ]; then
    if command -v jq >/dev/null 2>&1; then JQ_OK=1; else nc "jq not found, so package.json scripts could not be read"; fi
  fi
  if [[ "$extra" == *" any" ]]; then
    if [ -z "${ALL_PKGS_DONE[$where]+x}" ]; then
      ALL_PKGS_DONE[$where]=1
      if [ "$where" = now ]; then
        while IFS= read -r -d '' d; do
          case "/$d" in */node_modules/*) continue ;; esac
          case "$d" in package.json|*/package.json) [ -f "$ROOT/$d" ] && ALL_PKGS_READ+=("now:$d") ;; esac
        done < "$LIST.all"
      else
        while IFS= read -r d; do
          case "/$d" in */node_modules/*) continue ;; esac
          case "$d" in package.json|*/package.json) ALL_PKGS_READ+=("base:$d") ;; esac
        done < <(git -C "$ROOT" -c core.quotepath=off ls-tree -r --name-only "$BASE_ID" 2>/dev/null)
      fi
    fi
    for d in "${ALL_PKGS_READ[@]+"${ALL_PKGS_READ[@]}"}"; do [ "${d%%:*}" = "$where" ] && pkgs+=("${d#*:}"); done
  else
    places "$doc" "$cd"
    for b in "${PLACES[@]}"; do
      d="$b"
      while :; do
        pkgs+=("${d:+$d/}package.json")
        [ -n "$d" ] || break
        case "$d" in */*) d="${d%/*}" ;; *) d="" ;; esac
      done
    done
  fi
  for pkg in "${pkgs[@]+"${pkgs[@]}"}"; do
    [[ "$seen" == *$'\n'"$pkg"$'\n'* ]] && continue
    seen+="$pkg"$'\n'
    pkg_scripts "$where" "$pkg"; rc=$?
    case "$rc" in
      0) looked="${looked:+$looked, }$pkg"; [[ "$PK" == *$'\n'"$name"$'\n'* ]] && return 0 ;;
      2) bad="${bad:+$bad, }$pkg" ;;
    esac
  done
  if [ -n "$bad" ]; then WHY="no script '$name' found, and $bad could not be parsed"
  elif [ -n "$looked" ]; then WHY="no script '$name' in $looked"
  else WHY="no package.json beside the doc or above it"; fi
  return 1
}

# --- version stamps: what "the released version" is ----------------------------------------
# The nearest manifest's version, looking in the doc's directory and then each directory above it
# up to the root: a package.json "version", a pyproject.toml [project] or [tool.poetry] version,
# a <Version> in a *.csproj or Directory.Build.props. Nearest, so a monorepo package's README is
# held to its own package. Two manifests in one directory that disagree, or one that cannot be
# read, leave no version (never a guess). No manifest anywhere: the newest v<x.y.z> tag reachable
# from HEAD (from <base> when reading the base). Why the manifest first: the bump and the doc
# edit land in the same change, as a release does; the tag is made after the merge, so a stamp
# written for the release under way would read as newer than the tag.
dir_names() { # <where> <dir> -- the names of the files directly in <dir>
  if [ "$1" = now ]; then
    tr '\0' '\n' < "$LIST.all" | awk -v d="$2" '{ if (d == "") { if (index($0, "/") == 0) print } else if (index($0, d "/") == 1) { r = substr($0, length(d) + 2); if (index(r, "/") == 0) print r } }'
  else
    git -C "$ROOT" -c core.quotepath=off ls-tree --name-only "$BASE_ID" ${2:+"$2/"} 2>/dev/null | awk -v d="$2" '{ r = (d == "") ? $0 : substr($0, length(d) + 2); if (index(r, "/") == 0) print r }'
  fi
}
# dir_version <where> <dir> -- DV: the version its manifests name; 0 one, 1 none, 2 conflict or unreadable.
dir_version() {
  local where="$1" d="$2" n p v found=$'\n' count=0 bad=0
  while IFS= read -r n; do
    p="${d:+$d/}$n"; v=""
    case "$n" in
      package.json)
        if [ -z "$JQ_OK" ]; then
          command -v jq >/dev/null 2>&1 && JQ_OK=1 || nc "jq not found, so package.json versions could not be read"
        fi
        if v=$(read_at "$where" "$p" 2>/dev/null | jq -r 'if type == "object" and (.version | type) == "string" then .version else empty end' 2>/dev/null); then :; else bad=1; fi ;;
      pyproject.toml)
        v=$(read_at "$where" "$p" 2>/dev/null | tr -d '\r' | awk '/^\[/ { sec = ($0 ~ /^\[(project|tool\.poetry)\][ \t]*(#.*)?$/) } sec && match($0, /^version[ \t]*=[ \t]*"[^"]*"/) { s = substr($0, RSTART, RLENGTH); sub(/^[^"]*"/, "", s); sub(/"$/, "", s); print s; exit }') ;;
      *.csproj|Directory.Build.props)
        v=$(read_at "$where" "$p" 2>/dev/null | tr -d '\r' | sed -n 's:.*<Version>[[:space:]]*\([^<[:space:]]*\)[[:space:]]*</Version>.*:\1:p' | head -n 1) ;;
      *) continue ;;
    esac
    v="${v%%$'\n'*}"; v="${v#v}"
    [ -n "$v" ] || continue
    [[ "$found" == *$'\n'"$v"$'\n'* ]] || { found+="$v"$'\n'; count=$((count + 1)); }
    DV="$v"
  done < <(dir_names "$where" "$d")
  [ "$bad" = 0 ] || return 2
  [ "$count" -le 1 ] || return 2
  [ "$count" -eq 1 ] || return 1
  return 0
}
declare -A RELEASED=()
# released <where> <doc> -- REL (the version) and REL_SRC (where it came from); 1 when there is none.
released() {
  local where="$1" doc="$2" d rc key rev t
  d="${doc%/*}"; [ "$d" = "$doc" ] && d=""
  key="$where:$d"
  if [ -z "${RELEASED[$key]+x}" ]; then
    REL="" REL_SRC=""
    while :; do
      DV=""; dir_version "$where" "$d"; rc=$?
      if [ "$rc" = 0 ]; then REL="$DV"; REL_SRC="the manifest in ${d:-the repository root}"; break; fi
      if [ "$rc" = 2 ]; then REL_SRC="the manifest in ${d:-the repository root} is unreadable or its files disagree"; break; fi
      [ -n "$d" ] || {
        if [ "$where" = now ]; then rev=HEAD; else rev="$BASE_ID"; fi
        t=$(git -C "$ROOT" describe --tags --abbrev=0 --match 'v[0-9]*' "$rev" 2>/dev/null) || t=""
        t="${t#v}"
        if [[ "$t" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[A-Za-z][0-9A-Za-z.]*)?$ ]]; then REL="$t"; REL_SRC="the newest v* tag"
        else REL_SRC="no manifest version and no v<x.y.z> tag"; fi
        break
      }
      case "$d" in */*) d="${d%/*}" ;; *) d="" ;; esac
    done
    RELEASED[$key]="$REL|$REL_SRC"
  fi
  REL="${RELEASED[$key]%%|*}"; REL_SRC="${RELEASED[$key]#*|}"
  [ -n "$REL" ]
}
resolve_stamp() { # <where> <doc> <version the doc names>
  local where="$1" doc="$2" v="$3"
  KIND="stamp"
  if ! released "$where" "$doc"; then
    # A stamp that cannot be judged is never a pass. Now: no reading at all. At the base: counted.
    [ "$where" = now ] && nc "$doc says it covers $v, but the released version is unknown ($REL_SRC)"
    return 0
  fi
  [ "$v" = "$REL" ] && return 0
  WHY="the doc says it covers $v; the project is at $REL ($REL_SRC)"
  return 1
}

resolve() { # <where> <doc> <kind> <ref> <cd> <extra>
  case "$3" in
    L) resolve_link "$1" "$2" "$4" ;;
    P) resolve_path "$1" "$2" "$4" ;;
    F) resolve_file "$1" "$2" "$4" "$5" "$6" ;;
    S) resolve_script "$1" "$2" "$4" "$5" "$6" ;;
    V) resolve_stamp "$1" "$2" "$4" ;;
    X) return 2 ;;
    *) KIND=unclassified; WHY="an unknown record kind '$3'"; return 1 ;;
  esac
}

# --- the reading ----------------------------------------------------------------------------
N=0 URLS=0 HOLES=0 OLD=0 NCH=0
for f in "${DOCS[@]}"; do [ -n "${CHANGED[$f]+x}" ] && NCH=$((NCH + 1)); done
while IFS=$'\037' read -r doc ln kind ref cd extra; do
  [ -n "$doc" ] || continue
  resolve now "$doc" "$kind" "$ref" "$cd" "$extra"; rc=$?
  case "$rc" in
    0|3) continue ;;
    2) if [ "$kind" = X ]; then HOLES=$((HOLES + 1)); else URLS=$((URLS + 1)); fi; continue ;;
  esac
  k="$KIND" why="$WHY"
  if [ -z "${CHANGED[$doc]+x}" ]; then
    # A doc the change did not touch: count only what the change broke.
    resolve base "$doc" "$kind" "$ref" "$cd" "$extra"
    if [ $? -ne 0 ]; then OLD=$((OLD + 1)); continue; fi
    why="$why (it resolved at $BASE)"
  fi
  N=$((N + 1))
  printf 'unresolved: %s:%s: %s %s — %s\n' "$doc" "$ln" "$k" "$ref" "$why"
done < "$LIST.refs"

if [ "$ALL" = 1 ]; then
  printf 'docs_checked: %s (all checked whole)\n' "${#DOCS[@]}"
else
  printf 'docs_checked: %s (%s changed, checked whole; the rest checked for references this change broke)\n' "${#DOCS[@]}" "$NCH"
fi
printf 'not checked: %s external URL(s) (not fetched per phase), %s placeholder(s)\n' "$URLS" "$HOLES"
if [ "$ALL" = 1 ]; then
  printf 'not counted: 0 reference(s) already broken, in docs this change did not touch\n'
else
  printf 'not counted: %s reference(s) already broken at %s, in docs this change did not touch\n' "$OLD" "$BASE"
fi
printf 'docs: %s unresolved reference(s) in %s doc(s)\n' "$N" "${#DOCS[@]}"
[ "$N" -eq 0 ]
