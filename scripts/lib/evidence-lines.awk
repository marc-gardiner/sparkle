# Reads a task file's quality evidence lines (ROADMAP.md Phase 87, Wave 2 item 4;
# docs/quality-programme-design.md § Evidence lines). Shared by scripts/quality-evidence.sh --render, which
# checks and prints them for the trust package, and scripts/quality-profile.sh, which reads the
# latest reading per dimension across tasks (docs/quality-programme-design.md § The sparkle profile, first part), so both see one file the same way.
#
# The lines sit in a Trust Ledger block, under a `quality:` key, one `- <six fields>` line each.
# The block is `- phase: <n>` for a phase, or `- phase: -` for a task that drops `spec`: it has
# no phases, and one block stands for the whole task. Nothing else is read (a `## Quality Steps`
# section is no longer a place for evidence lines).
#
# Emits, in file order:
#   Q <TAB> phase <TAB> line             one evidence line, its leading "- " taken off;
#                                        phase is the number, or "-" for the task's one block
#   O <TAB> phase <TAB> count            a quality_off_by_default: line
{ sub(/\r$/, "") }
/^## / { sec = $0; sub(/^## +/, "", sec); sub(/[[:space:]]+$/, "", sec); inq = 0
         ph = ""; next }
sec == "Trust Ledger" && /^[[:space:]]*-[[:space:]]+phase:/ {
  v = $0; sub(/^[^:]*:[[:space:]]*/, "", v); sub(/[[:space:]]*(#.*)?$/, "", v)
  ph = (v ~ /^([0-9]+|-)$/) ? v : ""; inq = 0; next
}
sec != "Trust Ledger" { next }
ph == "" { next }
/^[[:space:]]*(-[[:space:]]+)?quality:/ { inq = 1; next }
/^[[:space:]]*(-[[:space:]]+)?quality_off_by_default:/ {
  n = $0; sub(/^.*quality_off_by_default:[[:space:]]*/, "", n); sub(/[[:space:]]*(#.*)?$/, "", n)
  print "O\t" ph "\t" n; inq = 0; next
}
inq && /^[[:space:]]*-[[:space:]]/ { l = $0; sub(/^[[:space:]]*-[[:space:]]+/, "", l); print "Q\t" ph "\t" l; next }
{ inq = 0 }
