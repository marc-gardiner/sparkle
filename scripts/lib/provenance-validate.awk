# Validates a work item's ledger against the workflow graph and the itinerary
# the item committed to (docs/workflow-graph-design.md §3c, §3d).
#
# Reads ONE combined stream: graph-parse records prefixed `G`, ledger-parse
# records prefixed `L`. Prefixing rather than reading two files keeps the two
# vocabularies from colliding (both parsers emit an ERRORS record) and keeps
# this program a single pass.
#
# Checks (P-codes are what the tests assert on):
#
#   P1  either input failed to parse
#   P2  the ledger names a node that is not in the graph
#   P3  adjacency — a recorded transition is not a legal edge
#   P4  justified skip — a node was skipped without `skip_when` declared and
#       the condition recorded true. An unrecorded skip is an omission, not an
#       optimisation
#   P5  completeness — the path starts at a declared entry point, and an `end`
#       node is the last thing on it
#   P6  a fork/gate/loop was traversed without recording the input class that
#       decided its edge
#   P7  a loop ran past the ceiling its itinerary fixed
#   P8  conformance — a node was entered that the active itinerary does not
#       include, or (with require_complete) an itinerary node was never visited
#   P9  a deviation event is malformed or unapproved
#   P10 an entry was abandoned — `entered` with no `completed`, and not last
#   P11 the itinerary set itself is inconsistent
#   P12 a fork's recorded result names a branch other than the one `next`
#       actually took — self-contradictory, even though `next` is a legal
#       edge of the fork by itself
#
# THE ENTRY LANE IS PER-INVOCATION, AND THAT CHANGES THREE CHECKS.
#
# A work item walks `entry.*` once per COMMAND, not once per item: plan, build,
# reflect and archive each run the prologue again. So the ledger is not one path
# but a series of SEGMENTS, each beginning at a declared entry point, with the
# lifecycle spine threaded through them. Three consequences:
#
#   P3  adjacency is judged on the lifecycle. A lifecycle node is checked against
#       the last non-`entry` node, not against `entry.dispatch-fork` which
#       happens to precede it. The prologue is a preamble, not a lifecycle
#       transition, and treating it as one would make every second command a
#       violation. The prologue's OWN chain is still checked, link by link.
#   P5  a declared entry point may always be entered. That is what "entry point"
#       means, and it is what lets the next command start. It is not a hole: the
#       first LIFECYCLE node on the ledger is checked against the entry-point
#       list too, so the prologue cannot be used to drop an item into
#       `land.archive` — and `entry.dispatch-fork` hands off only along an edge
#       that is legal from where the item actually is.
#   P8  conformance ignores `entry.*`. The itinerary is a template of the
#       LIFECYCLE path — which phases, which optional nodes, which order. The
#       prologue is neither optional nor a planning decision, so listing it would
#       add sixteen nodes to every itinerary that no one ever chose.
#
# Flags: -v require_complete=1   the run must have reached an `end` node
#        -v can_enter=<node-id>  transition check; prints PERMIT/REFUSE
#        -v item=<label>         what to call the work item in output

BEGIN { FS = "\t" }

function report(code, msg) { fail = 1; printf "  - %s %s\n", code, msg }

function in_list(needle, hay,   a, i, m) {
  m = split(hay, a, /[ \t]+/)
  for (i = 1; i <= m; i++) if (a[i] == needle) return 1
  return 0
}

# The prologue lane. Read off the id rather than configured: `<lane>.<name>` is
# validated by the graph validator (G4), so the prefix is already load-bearing.
function is_prologue(id) { return (id ~ /^entry\./) }

# --- graph ------------------------------------------------------------------
$1 == "G" && $2 == "PARSE"  { report("P1", "graph line " $3 ": " $4); next }
$1 == "G" && $2 == "ERRORS" { gerr = $3; gseen = 1; next }
$1 == "G" && $2 == "NODE"   { isnode[$3] = 1; next }
$1 == "G" && $2 == "F"      { gf[$3, $4] = $5; next }
$1 == "G" && $2 == "LIST" && $3 == "-" && $4 == "entry_points" { is_entry[$6] = 1; next }
$1 == "G" && $2 == "LIST" && $4 == "body" {
  if (firstbody[$3] == "") firstbody[$3] = $6
  next
}
$1 == "G" && $2 == "BRANCH" { gbranch[$3] = gbranch[$3] " " $5; gbranchtgt[$3, $4] = $5; next }

# --- ledger -----------------------------------------------------------------
$1 == "L" && $2 == "PARSE"  { report("P1", "ledger line " $3 ": " $4); next }
$1 == "L" && $2 == "ERRORS" { lerr = $3; lseen = 1; next }
$1 == "L" && $2 == "ITIN"       { itf[$3, $4] = $5; if (!known_itin[$3]++) itin_order[++nitin] = $3; next }
$1 == "L" && $2 == "ITINNODE"   { itnodes[$3] = itnodes[$3] " " $5; itn[$3]++; next }
$1 == "L" && $2 == "ITINBUDGET" { itbudget[$3, $4] = $5; next }
$1 == "L" && $2 == "ENT"        { nent = $3; etype[$3] = $4; eval[$3] = $5; next }
$1 == "L" && $2 == "ENTF"       { ef[$3, $4] = $5; next }
$1 == "L" && $2 == "ENTIN"      { ein[$3, $4] = $5; has_in[$3] = 1; next }

# --- checks -----------------------------------------------------------------
END {
  if (!gseen || !lseen) {
    print "provenance-validate: an input produced no ERRORS record — refusing to report a pass" > "/dev/stderr"
    exit 2
  }
  if (gerr > 0 || lerr > 0) { verdict(); exit (fail ? 1 : 0) }

  # --- P11 the itinerary set ------------------------------------------------
  active = ""
  for (i = 1; i <= nitin; i++) {
    v = itin_order[i]
    if (itn[v] == 0) report("P11", "itinerary v" v " lists no nodes")
    if (itf[v, "status"] == "active") {
      if (active != "") report("P11", "two itineraries are marked active (v" active " and v" v ") — exactly one is in force")
      active = v
    } else if (itf[v, "status"] != "superseded") {
      report("P11", "itinerary v" v " status must be active or superseded, got '" itf[v, "status"] "'")
    }
    if (itf[v, "confirmed_by"] == "")
      report("P11", "itinerary v" v " records no confirmed_by — an itinerary nobody approved is not a commitment")
  }
  if (nitin > 0 && active == "") report("P11", "no itinerary is marked active")

  # An itinerary must fix every ceiling the graph left to plan time.
  for (i = 1; i <= nitin; i++) {
    v = itin_order[i]
    m = split(itnodes[v], nn, /[ \t]+/)
    for (j = 1; j <= m; j++) {
      id = nn[j]
      if (id == "" || !isnode[id]) continue
      if (gf[id, "kind"] != "loop") continue
      if (gf[id, "budget"] ~ /^plan:/ && itbudget[v, id] == "")
        report("P11", "itinerary v" v " includes loop " id ", whose budget is " gf[id, "budget"] ", but fixes no ceiling for it")
    }
  }

  # P10 needs to know, for each entry, whether any NODE entry follows it —
  # not just whether it is the last entry outright. A replan/amend/restart
  # deviation (docs/workflow-graph-design.md) is documented as legitimate
  # mid-flight, right after a node is entered and before it completes; that
  # event carries no `completed` field of its own and is recorded right
  # after the still-open node, so the open node is no longer the LAST entry
  # once the deviation is appended, even though nothing about the position it
  # still occupies has changed. `e != nent` alone could not tell "abandoned"
  # apart from "current position, followed only by a deviation record."
  have_later_node = 0
  for (e = nent; e >= 1; e--) {
    later_node_after[e] = have_later_node
    if (etype[e] == "node") have_later_node = 1
  }

  # --- walk the ledger ------------------------------------------------------
  cur = (nitin > 0) ? itin_order[1] : ""
  prev = ""          # last node entry index, prologue included
  prev_life = ""     # last node entry index that is NOT in the prologue lane
  for (e = 1; e <= nent; e++) {

    if (etype[e] == "event") {
      ev = eval[e]
      if (ev != "amend" && ev != "replan" && ev != "restart")
        report("P9", "entry " e ": '" ev "' is not one of amend/replan/restart")
      if (ein[e, "class"] != "human")
        report("P9", "entry " e " (" ev "): input class is '" ein[e, "class"] "', but all three deviations are human-approved by construction")
      if (ein[e, "approved_by"] == "")
        report("P9", "entry " e " (" ev "): no approved_by — a deviation nobody approved is a drift, not a decision")
      if (ef[e, "reason"] == "")
        report("P9", "entry " e " (" ev "): no reason — the lesson is what makes a replan worth recording")
      tgt = ef[e, "itinerary"]
      if (tgt == "") report("P9", "entry " e " (" ev "): names no itinerary version to move to")
      else if (!known_itin[tgt]) report("P9", "entry " e " (" ev "): itinerary v" tgt " is not declared")
      else cur = tgt
      continue
    }

    id = eval[e]
    if (!isnode[id]) { report("P2", "entry " e ": '" id "' is not a node in the graph"); prev = ""; prev_life = ""; continue }
    if (ef[e, "entered"] == "") report("P10", "entry " e " (" id "): no 'entered' timestamp")

    # --- P5 the path starts at a declared entry point ------------------------
    if (!started) {
      started = 1
      if (!is_entry[id]) report("P5", "the path starts at " id ", which is not a declared entry point")
    }

    # The prologue must not be able to launder an item into the middle of the
    # lifecycle, so the FIRST lifecycle node is held to the entry-point list too.
    if (!is_prologue(id) && !started_life) {
      started_life = 1
      if (!is_entry[id])
        report("P5", "the lifecycle starts at " id ", which is not a declared entry point — the prologue is a way in, not a way past")
    }

    # --- P5 a segment may follow an end node only by starting over ------------
    if (prev != "" && gf[eval[prev], "kind"] == "end" && !is_entry[id])
      report("P5", "entry " prev " (" eval[prev] ") is an end node, so the ledger may only continue by re-entering at a declared entry point — got " id)

    # --- P8 conformance -------------------------------------------------------
    if (cur != "" && !is_prologue(id) && !in_list(id, itnodes[cur]))
      report("P8", "entry " e ": " id " is not in itinerary v" cur " — any step outside the template fails the run")
    # Visits are tracked globally, not per itinerary version: a replan
    # supersedes the template but does not un-traverse the nodes already
    # completed under the old one, and those are not re-entered.
    visited[id] = 1
    # A fork that took level_1_full is a single-phase item by definition (plan_ceiling).
    if (id == "spec.complexity-fork" && ein[e, "result"] == "level_1_full") single_phase = 1

    # --- P6 the decider is recorded ------------------------------------------
    # Only a COMPLETED entry can have recorded its decider: a node that has
    # been entered and not yet completed has not made the decision yet, so
    # demanding the class from it would flag every interruption at a fork as a
    # violation.
    kd = gf[id, "kind"]
    if ((kd == "fork" || kd == "gate" || kd == "loop") && ef[e, "completed"] != "") {
      if (ein[e, "class"] == "")
        report("P6", "entry " e " (" id "): records no input class, so the edge it took cannot be replayed or skip-checked")
      else if (ein[e, "class"] != gf[id, "decided_by"])
        report("P6", "entry " e " (" id "): recorded class '" ein[e, "class"] "' but the graph says this edge is decided by '" gf[id, "decided_by"] "'")
    }

    # --- P4 justified skip -----------------------------------------------------
    if (ein[e, "result"] == "skipped") {
      if (gf[id, "skip_when"] == "")
        report("P4", "entry " e " (" id "): recorded as skipped, but the node declares no skip_when — an unrecorded skip is an omission, not an optimisation")
      else if (ein[e, "skip_when"] == "")
        report("P4", "entry " e " (" id "): skipped without recording the condition that made it unnecessary")
      else if (ein[e, "skip_when"] != gf[id, "skip_when"])
        report("P4", "entry " e " (" id "): skipped on '" ein[e, "skip_when"] "' but the node declares skip_when '" gf[id, "skip_when"] "'")
    }

    # --- P7 loop iterations ----------------------------------------------------
    for (L in firstbody) if (firstbody[L] == id) iters[L]++

    # --- P10 abandoned entries -------------------------------------------------
    if (ef[e, "completed"] == "" && later_node_after[e])
      report("P10", "entry " e " (" id "): entered but never completed, and a later node entry exists — an interruption is the last thing on the ledger (a trailing deviation event aside) or it is a hole")

    # --- P3 adjacency ----------------------------------------------------------
    # Which entry this one has to follow on from. Inside the prologue it is the
    # previous link; for a lifecycle node it is the last LIFECYCLE node, because
    # the prologue that ran in between belongs to the invocation, not to the
    # path. Entering a declared entry point answers to nothing — that is the
    # command boundary, and it is where every segment begins.
    ref = ""
    if (!is_entry[id]) ref = is_prologue(id) ? prev : prev_life
    if (ref != "") {
      pid = eval[ref]
      declared = ef[ref, "next"]
      if (declared != "" && declared != id)
        report("P3", "entry " ref " (" pid ") recorded next=" declared " but entry " e " is " id)
    }

    if (ef[e, "completed"] != "") {
      nx = ef[e, "next"]
      if (kd == "end") {
        if (nx != "") report("P5", "entry " e " (" id "): an end node has no next")
        # An `end` that the itinerary never committed to is a stopped INVOCATION,
        # not a finished item — `entry.halt-end` is where a failed precondition
        # lands, and the work item is still exactly where it was.
        if (cur != "" && in_list(id, itnodes[cur])) reached_end = 1
        else if (cur == "") reached_end = 1
      } else if (nx == "") {
        report("P3", "entry " e " (" id "): completed without recording which edge it took")
      } else if (!in_list(nx, succ(id))) {
        report("P3", "entry " e " (" id "): next=" nx " is not a legal edge out of " id " (legal:" succ(id) " )")
      } else if (kd == "fork") {
        # P3 above only asks "is next ANY of this fork's branches" — succ(id)
        # unions every branch target regardless of which one was actually
        # taken, so it cannot tell a legal-but-wrong edge apart from the right
        # one. Nothing else cross-checks that the recorded `input.result`
        # (the fork's OWN name for the edge it took) agrees with `next` — a
        # ledger entry that claims one branch's result while recording the
        # OTHER branch's target as `next` is internally self-contradictory
        # and passed cleanly (bug hunt 2026-09-26, BUG-48).
        res = ein[e, "result"]
        if (res != "" && gbranchtgt[id, res] != nx)
          report("P12", "entry " e " (" id "): records result '" res "' (branch target: '" (gbranchtgt[id, res] != "" ? gbranchtgt[id, res] : "no such branch") "') but next=" nx " — the recorded result does not agree with the edge taken")
      }
    }

    prev = e
    if (!is_prologue(id)) prev_life = e
  }

  # --- P7 budgets -------------------------------------------------------------
  for (L in iters) {
    if (iters[L] == 0) continue
    ceil = gf[L, "budget"]
    if (ceil ~ /^plan:/) ceil = plan_ceiling(L)
    if (ceil == "") { report("P7", "loop " L " ran " iters[L] " time(s) with no ceiling in force"); continue }
    if (iters[L] > ceil + 0)
      report("P7", "loop " L " ran " iters[L] " time(s), over the ceiling of " ceil " its itinerary fixed")
  }

  # --- P5/P8 completeness -----------------------------------------------------
  if (require_complete) {
    if (!reached_end) report("P5", "the run has not reached an end node")
    if (cur != "") {
      m = split(itnodes[cur], nn, /[ \t]+/)
      for (j = 1; j <= m; j++)
        if (nn[j] != "" && !visited[nn[j]])
          report("P8", "itinerary v" cur " includes " nn[j] ", which was never entered")
    }
  }

  if (can_enter != "") { transition(); exit (permitted ? 0 : 1) }
  verdict()
  exit (fail ? 1 : 0)
}

# Legal successors of a node: its next, a gate failure edge, every fork branch,
# and — for a loop — the first node of its body.
function succ(id,   s) {
  s = ""
  if (gf[id, "next"] != "")    s = s " " gf[id, "next"]
  if (gf[id, "on_fail"] != "") s = s " " gf[id, "on_fail"]
  if (gbranch[id] != "")       s = s " " gbranch[id]
  if (firstbody[id] != "")     s = s " " firstbody[id]
  return s
}

# The transition check (design §3d): the primary enforcement, and it fails
# closed. Writing the provenance entry IS the gate, so an entry that would not
# be permitted is never written.
function transition(   last, lastlife, i, why, L, ceil, resuming) {
  permitted = 0
  if (fail) {
    printf "REFUSE %s -> %s\n", label(), can_enter
    print "  the ledger does not currently validate; fix it before entering another node"
    return
  }
  if (!isnode[can_enter]) {
    printf "REFUSE %s -> %s\n", label(), can_enter
    print "  '" can_enter "' is not a node in the graph"
    return
  }
  last = 0
  for (i = nent; i >= 1; i--) if (etype[i] == "node") { last = i; break }
  lastlife = 0
  for (i = nent; i >= 1; i--) if (etype[i] == "node" && !is_prologue(eval[i])) { lastlife = i; break }

  resuming = 0
  if (last != 0 && ef[last, "completed"] == "") {
    # An open node outranks everything below: it is the interruption, and
    # re-entry at it is what resumption IS. Starting the next command's prologue
    # on top of it would bury the signal.
    if (can_enter != eval[last]) why = "entry " last " (" eval[last] ") is still open — resume it, or complete it first"
    else resuming = 1
  } else if (is_entry[can_enter]) {
    # A declared entry point may always be entered. This is the command
    # boundary: the previous invocation finished its node and this one starts
    # its prologue. Nothing before it constrains it.
    why = ""
  } else if (last == 0) {
    why = "the ledger is empty, so only a declared entry point may be entered"
  } else if (!in_list(can_enter, succ(eval[last]))) {
    why = "not a legal edge out of " eval[last] " (legal:" succ(eval[last]) " )"
  } else if (is_prologue(eval[last]) && !is_prologue(can_enter) && lastlife != 0 &&
             !in_list(can_enter, succ(eval[lastlife]))) {
    # Handing off out of the prologue: legal as a fork branch, but it must also
    # be somewhere the item can actually go from where it actually is. This is
    # the check that stops `entry.dispatch-fork` becoming a way to reach any
    # lifecycle node from any other.
    why = "the prologue hands off to " can_enter ", which is not a legal edge out of " eval[lastlife] " (legal:" succ(eval[lastlife]) " )"
  }
  if (why == "" && cur != "" && !is_prologue(can_enter) && !in_list(can_enter, itnodes[cur]))
    why = "itinerary v" cur " does not include it — amend or replan first"
  # Resuming the open node is not a new iteration: that iteration was already
  # counted when it was entered. Charging it again refused the resumption of
  # the LAST budgeted iteration — an interrupted final phase could never be
  # picked back up, only escalated, though nothing about it had run over
  # (bug hunt 2026-09-27, BUG-67).
  if (why == "" && !resuming && firstbody_owner(can_enter) != "") {
    L = firstbody_owner(can_enter)
    ceil = gf[L, "budget"]
    if (ceil ~ /^plan:/) ceil = plan_ceiling(L)
    if (ceil != "" && iters[L] + 1 > ceil + 0)
      why = "loop " L " has used its ceiling of " ceil " — escalate per its 'escalate' field"
  }

  if (why != "") { printf "REFUSE %s -> %s\n  %s\n", label(), can_enter, why; return }
  permitted = 1
  printf "PERMIT %s -> %s\n", label(), can_enter
}

# The ceiling for a loop whose budget is left to plan time (`plan:phase_count`).
# It comes from the active itinerary. `/sparkle:task --full` never runs
# /sparkle:plan, so its ledger has none, and without this the first build.build entry
# failed P7 ("no ceiling in force"). The one case with a defined answer is a fork that
# recorded level_1_full: Level 1 is a single phase, so the ceiling is 1. Any other item
# with no itinerary still has no ceiling, and P7 still fails it, closed.
function plan_ceiling(L) {
  if (cur != "") return itbudget[cur, L]
  return single_phase ? 1 : ""
}

function firstbody_owner(id,   L) {
  for (L in firstbody) if (firstbody[L] == id) return L
  return ""
}

function label() { return (item != "") ? item : "work item" }

function verdict(   i, last) {
  if (fail) { printf "FAIL  %s\n", label(); return }
  last = 0
  for (i = nent; i >= 1; i--) if (etype[i] == "node") { last = i; break }
  if (last == 0) printf "PASS  %s (empty ledger)\n", label()
  else if (ef[last, "completed"] == "")
    printf "PASS  %s (%d entries, in flight at %s)\n", label(), nent, eval[last]
  else if (reached_end)
    printf "PASS  %s (%d entries, complete)\n", label(), nent
  else
    printf "PASS  %s (%d entries, last completed %s)\n", label(), nent, eval[last]
}
