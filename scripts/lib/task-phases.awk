# Reads a task file's build state: its phases, their Trust Ledger blocks, and any open
# design. One parser, so scripts/phase-approval-check.sh (the gate) and
# scripts/scout-ready.sh (the plan view's step column) cannot disagree about what a
# phase is.
#
# Emits, tab-separated, one record per line:
#   ROADMAP                        the file has an `## Implementation Roadmap` section
#   P <n> <ticked 0|1> <tmpl 0|1>  one `### Phases` line; tmpl = 1 when its name is
#                                  still the template's `[...]` placeholder
#   B <n>                          a Trust Ledger block for phase <n>
#   V <n> <verdict>                that block's phase_gate verdict (empty when it has none)
#   D                              an unticked `## Design Decisions` line that is not the
#                                  template's `[Architecture | ...]` placeholder
#
# The Trust Ledger's own example block (`- phase: [N]`) is not a phase: only a numeric
# `phase:` counts. Only `### Phases` lines of the form `- [x] Phase <N>` are phases;
# the New Source Files checkboxes are not.

{ sub(/\r$/, "") }
/^## / {
  sec = $0; sub(/^## +/, "", sec); sub(/[[:space:]]+$/, "", sec)
  sub3 = ""
  if (sec == "Implementation Roadmap") print "ROADMAP"
  next
}
/^### / { sub3 = $0; sub(/^### +/, "", sub3); sub(/[[:space:]]+$/, "", sub3); next }
sec == "Implementation Roadmap" && sub3 == "Phases" && /^[[:space:]]*[-*] \[[ xX]\] Phase [0-9]+/ {
  t = ($0 ~ /\[[xX]\]/) ? 1 : 0
  n = $0; sub(/^.*\] Phase /, "", n); sub(/[^0-9].*$/, "", n)
  name = $0; sub(/^.*\] Phase [0-9]+:?[[:space:]]*/, "", name)
  tmpl = (name == "" || name ~ /^\[.*\][[:space:]]*$/) ? 1 : 0
  print "P\t" n "\t" t "\t" tmpl
  next
}
sec == "Design Decisions" && /^[[:space:]]*[-*] \[ \] / {
  rest = $0; sub(/^[[:space:]]*[-*] \[ \] /, "", rest)
  if (rest !~ /^\[/) print "D"
  next
}
sec == "Trust Ledger" && /^[[:space:]]*-[[:space:]]+phase:/ {
  v = $0; sub(/^[^:]*:[[:space:]]*/, "", v); sub(/[[:space:]]*(#.*)?$/, "", v)
  cur = (v ~ /^[0-9]+$/) ? v : ""
  if (cur != "") print "B\t" cur
  next
}
sec == "Trust Ledger" && cur != "" && /^[[:space:]]*phase_gate:/ {
  v = $0
  if (match(v, /verdict:[[:space:]]*"?[a-z-]+/)) {
    v = substr(v, RSTART, RLENGTH); sub(/^verdict:[[:space:]]*"?/, "", v)
  } else v = ""
  print "V\t" cur "\t" v
}
