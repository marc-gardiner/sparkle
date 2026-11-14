# Strict-subset parser for the quality registry, context/quality-registry.yaml (ROADMAP.md
# Phase 87, Wave 2 item 2). Shared by scripts/quality-registry-check.sh and the tests, so the
# gate and every later reader see one file the same way. No yq: awk reads the subset below.
#
# The list sits under a column-0 `dimensions:` key (a trailing `# comment` is allowed, and
# `dimensions: []` is a present, empty list). An entry starts at `  - key: value`; its
# other fields are `    key: value`. Blank lines and `#` comment lines are skipped anywhere.
# A value may be wrapped in "double" or 'single' quotes, which are taken off.
#
# Emits:
#   F <TAB> entry-index <TAB> line <TAB> key <TAB> value
#   BAD <TAB> line <TAB> text           a line inside the list it cannot read, a column-0 list
#                                       item (`- key: value`) among them
#   NOLIST                              no `dimensions:` key at all
function unquote(v) {
  if (v ~ /^".*"$/ || v ~ /^\047.*\047$/) v = substr(v, 2, length(v) - 2)
  return v
}
{ sub(/\r$/, "") }
/^[[:space:]]*$/ || /^[[:space:]]*#/ { next }
# `dimensions: []` is YAML's empty list, and a trailing comment is not a value (BUG-156).
/^dimensions:[[:space:]]*\[[[:space:]]*\][[:space:]]*(#.*)?$/ { in_list = 0; seen = 1; next }
/^dimensions:[[:space:]]*(#.*)?$/ { in_list = 1; seen = 1; next }
!in_list { next }
# YAML allows a list at its key's own indent (`- id: x` in column 0). This subset reads one shape
# only, so such an item is refused, not taken for the next top-level key: that dropped every
# entry in silence and every reader fell back to the registry defaults (bug hunt 2026-11-13,
# BUG-340). The list stays open, so its `  key:` lines are refused too.
/^- / { printf "BAD\t%d\t%s\n", NR, $0; next }
/^[^[:space:]]/ { in_list = 0; next }            # the next top-level key
match($0, /^  - [a-z_]+:/) {
  n++
  line = substr($0, 5)
}
!match($0, /^  - [a-z_]+:/) && match($0, /^    [a-z_]+:/) {
  if (n == 0) { printf "BAD\t%d\t%s\n", NR, $0; next }
  line = substr($0, 5)
}
!match($0, /^  - [a-z_]+:/) && !match($0, /^    [a-z_]+:/) { printf "BAD\t%d\t%s\n", NR, $0; next }
{
  key = line; sub(/:.*/, "", key)
  val = line; sub(/^[a-z_]+:[[:space:]]*/, "", val); sub(/[[:space:]]+$/, "", val)
  printf "F\t%d\t%d\t%s\t%s\n", n, NR, key, unquote(val)
}
END { if (!seen) print "NOLIST" }
