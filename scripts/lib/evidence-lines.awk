# Reads a task file's quality evidence lines (ROADMAP.md Phase 87, Wave 2 item 4;
# docs/quality-programme-design.md § 14). Shared by scripts/quality-evidence.sh --render, which
# checks and prints them for the trust package, and scripts/quality-profile.sh, which reads the
# latest reading per dimension across tasks (§ 22), so both see one file the same way.
#
# The lines sit in a phase's Trust Ledger block (`- phase: <n>`) or in a no-spec task's
# ## Quality Steps block, under a `quality:` key, one `- <six fields>` line each.
#
# Emits, in file order:
#   Q <TAB> phase <TAB> line             one evidence line, its leading "- " taken off;
#                                        phase is the number, or "-" for ## Quality Steps
#   O <TAB> phase <TAB> count            a quality_off_by_default: line
{ sub(/\r$/, "") }
/^## / { sec = $0; sub(/^## +/, "", sec); sub(/[[:space:]]+$/, "", sec); inq = 0
         ph = (sec == "Quality Steps") ? "-" : ""; next }
sec == "Trust Ledger" && /^[[:space:]]*-[[:space:]]+phase:/ {
  v = $0; sub(/^[^:]*:[[:space:]]*/, "", v); sub(/[[:space:]]*(#.*)?$/, "", v)
  ph = (v ~ /^[0-9]+$/) ? v : ""; inq = 0; next
}
sec != "Trust Ledger" && sec != "Quality Steps" { next }
ph == "" { next }
/^[[:space:]]*(-[[:space:]]+)?quality:/ { inq = 1; next }
/^[[:space:]]*(-[[:space:]]+)?quality_off_by_default:/ {
  n = $0; sub(/^.*quality_off_by_default:[[:space:]]*/, "", n); sub(/[[:space:]]*(#.*)?$/, "", n)
  print "O\t" ph "\t" n; inq = 0; next
}
inq && /^[[:space:]]*-[[:space:]]/ { l = $0; sub(/^[[:space:]]*-[[:space:]]+/, "", l); print "Q\t" ph "\t" l; next }
{ inq = 0 }
