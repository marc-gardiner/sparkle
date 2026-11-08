#!/usr/bin/env bash
# Sourced, not run. The commands a project records in .sparkle/standards.md § Test Execution
# Strategy, read the one way every Sparkle script reads them, and where the generated per-pr
# workflow carries the Install one (docs/quality-programme-design.md §§ 51 and 53).
#
# scripts/flake-scan.sh reads the Full Suite block with it; scripts/recorded-install.sh, which the
# scheduled workflow runs, and scripts/quality-ci.sh, which writes the per-pr workflow, read the
# Install block with it. So the per-pr job and the scheduled run install the same thing.

# standards_block <standards.md> <heading> -- the command lines of the first fenced block under
# the first heading whose text is <heading>, or <heading> then a space and more
# (`#### Full Suite (run once at each phase boundary)`). Fences are tracked everywhere, so a
# `# comment` inside another section's block is never taken for a heading. Lines that are blank,
# a `#` comment or a [placeholder] (a `[` with no space after it, so a `[ -f x ] && ...` test line
# is kept) are left out. Prints nothing when the file, the heading or a command is missing.
standards_block() {
  [ -f "$1" ] || return 0
  awk -v want="$2" '
    { sub(/\r$/, "") }
    /^```/ { fence = !fence; if (inl && !fence) done = 1; next }
    fence { if (inl && !done && $0 !~ /^[[:space:]]*(#|\[[^[:space:]]|$)/) print; next }
    /^#+ / { h = $0; sub(/^#+ +/, "", h); inl = (h == want || index(h, want " ") == 1) }' "$1"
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
