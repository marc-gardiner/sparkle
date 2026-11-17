#!/usr/bin/env bash
# Sourced, not run. The one reader of .sparkle/profile.md's `## Commands` section, and the one
# list of the project's own docs (ROADMAP.md Phase 69).
#
# Commands: scripts/flake-scan.sh (Full Suite), scripts/recorded-install.sh and
# scripts/quality-ci.sh (Install; quality-ci.sh also Full Suite, Build, Lint, Type Check),
# scripts/eval-run.sh and scripts/eval-nightly.sh (Evals) and scripts/latency-apdex.sh (Latency)
# all read their command with profile_command, so a block is read the same way everywhere. The
# per-pr workflow's install step and the scheduled run's install are the same block, read the same
# way (docs/quality-programme-design.md § Flake detection, nightly and § One recorded install).
#
# Docs: scripts/profile-check.sh --provenance and templates/sparkle-probe.sh's DOCS section both
# use profile_docs, so what the probe lists and what the provenance scan compares are one list.

# A placeholder line is only `[...]`, as in `[your test command]` (BUG-330). The bracket pairs avoid
# backslashes, so awk's -v reads the pattern as written. profile_command and profile-check.sh's `commands` check
# both use this one pattern.
PROFILE_PLACEHOLDER_RE='^[[:space:]]*[[][^]]*[]][[:space:]]*$'

# profile_is_placeholder <line> -- succeeds when the line is a [placeholder].
profile_is_placeholder() { [[ "$1" =~ $PROFILE_PLACEHOLDER_RE ]]; }

# profile_command <profile.md> <Name> -- the command lines of the first fenced block under the
# first `### <Name>` heading that sits inside `## Commands`. A `### Install` in any other section
# is never read. Fences are tracked everywhere, so a `# comment` inside a block is never taken
# for a heading. Lines that are blank, a `#` comment or a [placeholder] (a line that is only
# `[...]`, such as `[your test command]`) are left out; `[[ -f x ]] && ...`, `[ -f x ] && ...` and
# `[Environment]::...` are commands and are kept. Prints nothing when the file, the section, the
# heading or a command is missing, or when the heading holds `None: <reason>`.
profile_command() {
  [ -f "$1" ] || return 0
  awk -v want="$2" -v ph="$PROFILE_PLACEHOLDER_RE" '
    { sub(/\r$/, "") }
    /^```/ { fence = !fence; if (inl && !fence) done = 1; next }
    fence { if (inl && !done && $0 !~ /^[[:space:]]*(#|$)/ && $0 !~ ph) print; next }
    /^# / { inc = 0; inl = 0; next }
    /^## / { inc = ($0 ~ /^## +Commands[[:space:]]*$/); inl = 0; next }
    /^### / { h = $0; sub(/^### +/, "", h); sub(/[[:space:]]+$/, "", h)
              inl = (inc && !seen && h == want); if (inl) seen = 1; next }
    /^####+ / { inl = 0 }' "$1"
}

# profile_command_state <profile.md> <Name> -- what the profile says about <Name>, one word:
#   command  a fenced block with at least one command line (profile_command prints it)
#   none     a `None: <reason>` line and no block: confirmed none, do not guess
#   empty    a fenced block with no command line (comments or placeholders only), or a heading
#            with neither a block nor a `None:` line
#   absent   no `### <Name>` heading under `## Commands`, or no file
# scripts/profile-check.sh's `commands` check and the readers that tell "not recorded" from "none" use it.
profile_command_state() {
  [ -f "$1" ] || { echo absent; return 0; }
  if [ -n "$(profile_command "$1" "$2")" ]; then echo command; return 0; fi
  awk -v want="$2" '
    { sub(/\r$/, "") }
    /^```/ { fence = !fence; next }
    fence { next }
    /^# / { inl = 0; inc = 0; next }
    /^## / { inl = 0; inc = ($0 ~ /^## +Commands[[:space:]]*$/); next }
    /^### / { h = $0; sub(/^### +/, "", h); sub(/[[:space:]]+$/, "", h)
              inl = (inc && !seen && h == want); if (inl) { seen = 1; found = 1 }; next }
    /^####+ / { inl = 0; next }
    inl && /^None:/ { none = 1 }
    END { if (!found) print "absent"; else if (none) print "none"; else print "empty" }' "$1"
}

# profile_docs [<repo>] -- the project's own docs, one tracked path per line, sorted, from
# `git ls-files` in <repo> (default: the current directory). Tracked files only: a gitignored
# path (a scratch folder of generated HTML, say) is never a doc. The list, in one place:
#   README*, CONTRIBUTING*, ARCHITECTURE*          at the repo root
#   AGENTS.md, CLAUDE.md, .editorconfig            at the repo root
#   docs/**/*.md                                   two levels (docs/x.md, docs/a/x.md), the first 40
#   ADR folders: docs/adr/, docs/decisions/, and the repo root's adr/ and ADR*, the first 40 files
#   CI workflow files: .github/workflows/*.yml and *.yaml, and .gitlab-ci.yml
# Names match without regard to case. Prints nothing when <repo> is not a git checkout.
profile_docs() {
  git -C "${1:-.}" -c core.quotepath=off ls-files 2>/dev/null | tr -d '\r' | LC_ALL=C sort | awk '
    { p = $0; lp = tolower(p); n = split(lp, a, "/"); base = a[n]
      if (n == 1) {
        if (base ~ /^(readme|contributing|architecture|adr)/ || base == "agents.md" || base == "claude.md" || base == ".editorconfig" || base == ".gitlab-ci.yml") { print p; next }
      }
      if (a[1] ~ /^adr/ && n > 1) { if (++adr <= 40) print p; next }
      if (lp ~ /^docs\/(adr|decisions)\//) { if (++adr <= 40) print p; next }
      if (lp ~ /^docs\/[^\/]+\.md$/ || lp ~ /^docs\/[^\/]+\/[^\/]+\.md$/) { if (++docs <= 40) print p; next }
      if (n == 3 && a[1] == ".github" && a[2] == "workflows" && (base ~ /\.yml$/ || base ~ /\.yaml$/)) print p
    }' | LC_ALL=C sort -u
}

# perpr_install_lines <stdin> -- the generated per-pr workflow's install step: the lines of its
# `run: |` block, without their 10 spaces of indent, as scripts/quality-ci.sh writes them.
# Prints nothing when the file has no install step (no Install command was recorded).
perpr_install_lines() {
  awk '
    { sub(/\r$/, "") }
    s == 0 && $0 == "      - name: install" { s = 1; next }
    s == 1 && $0 == "        run: |" { s = 2; next }
    s == 2 && /^          / { print substr($0, 11); next }
    s { exit }'
}
