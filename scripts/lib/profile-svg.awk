# The sparkle profile's pictures, drawn from scripts/quality-profile.sh --rows (ROADMAP.md
# Phase 87, Wave 3c item 1b; docs/quality-programme-design.md § 22 and § 24). Called by
# scripts/quality-profile-svg.sh, twice: MODE=check reads and checks the rows and writes
# nothing; MODE=draw (run only after a clean check) writes OUT/radar.svg and one
# OUT/family-<family>.svg per family, and prints each path.
#
# It draws what the rows say and computes no distance or state of its own: a point's place on
# its spoke is the row's distance times the ring's radius, a bar's length the row's distance
# times the bar's width. Every number is printed with one fixed format, nothing reads a clock,
# and elements come out in row order, so the same rows give the same bytes.
#
# The looks (one per state, so none is told apart by colour alone):
#   met          green, solid           below        red, solid
#   hollow       grey, dashed "6 4"; its point, if it has a distance, is open (white)
#   advise-only  purple, dotted "1 4"   not-applied  light grey, dash-dot "10 3 2 3"
#   none-chosen  pale grey, sparse "2 8"
#   advise (a dimension's flag)   its bar is pale (fill-opacity 0.35), with a dotted outline
#   overridden (a dimension's flag)  an open amber diamond on its family's ring; a dashed amber target tick

BEGIN { FS = "\t"; nf = 0; bad = 0 }

function fail(msg) {
  printf "quality-profile-svg: FAIL — line %d: %s\n", NR, msg
  bad = 1
  exit 1
}

function okdist(d) { return d == "-" || d ~ /^(0\.[0-9][0-9]|1\.00)$/ }

{ sub(/\r$/, "") }
/^$/ { next }
{
  for (i = 1; i <= NF; i++) if ($i == "") fail("an empty field (the rows write - for an empty value)")
  if ($1 == "family") {
    if (NF != 5) fail("a family row has 5 fields; this one has " NF)
    if ($2 !~ /^[a-z0-9]+(-[a-z0-9]+)*$/) fail("family '" $2 "' is not a slug, so it cannot name a file")
    if ($2 in famidx) fail("family '" $2 "' appears twice")
    if ($3 !~ /^(met|below|hollow|advise-only|not-applied|none-chosen)$/) fail("family state '" $3 "' is not in the row format")
    if (!okdist($4)) fail("distance '" $4 "' is neither - nor 1.00 nor a value cut to two places")
    nf++; fam[nf] = $2; famidx[$2] = nf; fstate[nf] = $3; fdist[nf] = $4; fby[nf] = $5; nd[nf] = 0; nn[nf] = 0
  } else if ($1 == "dimension") {
    if (NF != 11) fail("a dimension row has 11 fields; this one has " NF)
    if (nf == 0 || $2 != fam[nf]) fail("dimension '" $3 "' is not under its family's row")
    if ($4 !~ /^(enforce|advise)$/) fail("mode '" $4 "' is not in the row format")
    if ($5 !~ /^(met|below|hollow|not-applied)$/) fail("dimension state '" $5 "' is not in the row format")
    if (!okdist($6)) fail("distance '" $6 "' is neither - nor 1.00 nor a value cut to two places")
    k = ++nd[nf]
    did[nf, k] = $3; dmode[nf, k] = $4; dstate[nf, k] = $5; ddist[nf, k] = $6; dmeas[nf, k] = $7
    dthr[nf, k] = $8; dflags[nf, k] = $9; dfrom[nf, k] = $10; dnote[nf, k] = $11
  } else if ($1 == "na") {
    if (NF != 4) fail("an na row has 4 fields; this one has " NF)
    if (nf == 0 || $2 != fam[nf]) fail("n/a dimension '" $3 "' is not under its family's row")
    k = ++nn[nf]; nid[nf, k] = $3; nreason[nf, k] = $4
  } else if ($1 == "gap") {
    # The gaps, cheapest to close first (design record § 63). Checked, never drawn: the
    # pictures keep registry order, and the order of work is the text table's.
    if (NF != 8) fail("a gap row has 8 fields; this one has " NF)
    if ($4 != "enforce" && $4 != "advise") fail("gap mode '" $4 "' is not in the row format")
    if ($5 !~ /^(below|hollow)$/) fail("gap state '" $5 "' is not in the row format (a gap is below or hollow)")
    if ($6 !~ /^(rerun|fix|raise|build)$/) fail("gap cost '" $6 "' is not in the row format (rerun, fix, raise, build)")
    if (!okdist($8)) fail("distance '" $8 "' is neither - nor 1.00 nor a value cut to two places")
  } else fail("row kind '" $1 "' is not in the row format (family, dimension, na, gap)")
}

END {
  if (bad) exit 1
  if (nf != 9) { printf "quality-profile-svg: FAIL — the rows need nine family rows, one spoke per family (§ 22 D5); these have %d\n", nf; exit 1 }
  if (MODE != "draw") exit 0
  radar()
  for (f = 1; f <= nf; f++) drill(f)
}

# --- shared ---------------------------------------------------------------------------------
function esc(s) {
  gsub(/&/, "\\&amp;", s); gsub(/</, "\\&lt;", s); gsub(/>/, "\\&gt;", s); gsub(/"/, "\\&quot;", s)
  return s
}
function fmt(v) { v = sprintf("%.1f", v); if (v == "-0.0") v = "0.0"; return v }
function words(st) {
  if (st == "advise-only") return "advise only"
  if (st == "not-applied") return "not applied"
  if (st == "none-chosen") return "none chosen"
  return st
}
# style <state> -- sets SC (stroke colour), SW (stroke width), SD (dash pattern) for a state.
function style(st) {
  if (st == "met")              { SC = "#1b7f3b"; SW = "2";   SD = "none" }
  else if (st == "below")       { SC = "#b3261e"; SW = "2";   SD = "none" }
  else if (st == "hollow")      { SC = "#555555"; SW = "2";   SD = "6 4" }
  else if (st == "advise-only") { SC = "#6a4fb3"; SW = "1.5"; SD = "1 4" }
  else if (st == "not-applied") { SC = "#9e9e9e"; SW = "1";   SD = "10 3 2 3" }
  else                          { SC = "#c4c4c4"; SW = "1";   SD = "2 8" }
}
function flag(fl, name,   n, i, part) {
  n = split(fl, part, ",")
  for (i = 1; i <= n; i++) {
    if (part[i] == name) return "yes"
    if (index(part[i], name ":") == 1) return substr(part[i], length(name) + 2)
  }
  return ""
}
function header(out, w, h) {
  print "<?xml version=\"1.0\" encoding=\"UTF-8\"?>" > out
  printf "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"%d\" height=\"%d\" viewBox=\"0 0 %d %d\" font-family=\"sans-serif\" font-size=\"12\">\n", w, h, w, h > out
  printf "<rect width=\"%d\" height=\"%d\" fill=\"#ffffff\"/>\n", w, h > out
}

# --- the radar ------------------------------------------------------------------------------
function ring(out, cls, d, stroke, width,   i, pts) {
  pts = ""
  for (i = 1; i <= nf; i++) pts = pts (i > 1 ? " " : "") fmt(CXC + d * RAD * UX[i]) "," fmt(CYC + d * RAD * UY[i])
  printf "<polygon class=\"%s\" points=\"%s\" fill=\"none\" stroke=\"%s\" stroke-width=\"%s\"/>\n", cls, pts, stroke, width > out
}
function px(i) { return fmt(CXC + fdist[i] * RAD * UX[i]) }
function py(i) { return fmt(CYC + fdist[i] * RAD * UY[i]) }

function radar(   out, pi, i, j, k, d, all, x, y, lx, ly, anchor, ov, dy, lab) {
  out = OUT "/radar.svg"
  CXC = 380; CYC = 330; RAD = 200
  pi = atan2(0, -1)
  for (i = 1; i <= nf; i++) { UX[i] = cos(-pi / 2 + 2 * pi * (i - 1) / nf); UY[i] = sin(-pi / 2 + 2 * pi * (i - 1) / nf) }
  header(out, 760, 690)
  print "<title>Sparkle profile: each family at its weakest counted dimension</title>" > out
  print "<text class=\"title\" x=\"380\" y=\"28\" text-anchor=\"middle\" font-size=\"16\" font-weight=\"bold\">Sparkle profile</text>" > out
  print "<text class=\"hint\" x=\"380\" y=\"48\" text-anchor=\"middle\" font-size=\"11\" fill=\"#555555\">One spoke per family, at its weakest counted dimension. The ring is the target: on it is met (1.00), the centre is 0.00.</text>" > out
  for (k = 1; k <= 3; k++) ring(out, "grid", k / 4, "#e6e6e6", "1")
  ring(out, "target-ring", 1, "#333333", "1.5")

  # The shape: a line between two neighbouring spokes only when both rows carry a distance.
  all = 1; d = ""
  for (i = 1; i <= nf; i++) if (fdist[i] == "-") all = 0
  if (all) {
    for (i = 1; i <= nf; i++) d = d (i == 1 ? "M " : " L ") px(i) " " py(i)
    printf "<path class=\"shape shape-closed\" d=\"%s Z\" fill=\"#1b7f3b\" fill-opacity=\"0.12\" stroke=\"#1b7f3b\" stroke-width=\"2\"/>\n", d > out
  } else {
    for (i = 1; i <= nf; i++) {
      j = i % nf + 1
      if (fdist[i] != "-" && fdist[j] != "-") d = d (d == "" ? "" : " ") "M " px(i) " " py(i) " L " px(j) " " py(j)
    }
    if (d != "") printf "<path class=\"shape\" d=\"%s\" fill=\"none\" stroke=\"#1b7f3b\" stroke-width=\"2\"/>\n", d > out
  }

  for (i = 1; i <= nf; i++) {
    style(fstate[i])
    lab = words(fstate[i]) (fdist[i] == "-" ? "" : (fstate[i] == "hollow" ? ", fresh ones at " : ", ") fdist[i])
    printf "<g class=\"family\" data-family=\"%s\" data-state=\"%s\">\n", esc(fam[i]), fstate[i] > out
    printf "<title>%s: %s%s</title>\n", esc(fam[i]), esc(lab), (fby[i] == "-" ? "" : ", decided by " esc(fby[i])) > out
    x = fmt(CXC + RAD * UX[i]); y = fmt(CYC + RAD * UY[i])
    printf "<line class=\"spoke spoke-%s\" x1=\"%s\" y1=\"%s\" x2=\"%s\" y2=\"%s\" stroke=\"%s\" stroke-width=\"%s\" stroke-dasharray=\"%s\" stroke-linecap=\"round\"/>\n", fstate[i], fmt(CXC), fmt(CYC), x, y, SC, SW, SD > out
    if (fdist[i] != "-")
      printf "<circle class=\"point point-%s\" cx=\"%s\" cy=\"%s\" r=\"5\" fill=\"%s\" stroke=\"%s\" stroke-width=\"2\"/>\n", fstate[i], px(i), py(i), (fstate[i] == "hollow" ? "#ffffff" : SC), SC > out
    ov = ""
    for (k = 1; k <= nd[i]; k++) if (flag(dflags[i, k], "overridden") != "") ov = ov (ov == "" ? "" : ", ") did[i, k]
    if (ov != "")
      printf "<path class=\"overridden\" data-for=\"%s\" d=\"M %s %s l 7 7 l -7 7 l -7 -7 Z\" fill=\"none\" stroke=\"#b36b00\" stroke-width=\"2\"><title>target looser than the registry's on: %s</title></path>\n", esc(fam[i]), x, fmt(CYC + RAD * UY[i] - 7), esc(ov) > out
    lx = CXC + (RAD + 18) * UX[i]; ly = CYC + (RAD + 18) * UY[i]
    anchor = (UX[i] > 0.2) ? "start" : ((UX[i] < -0.2) ? "end" : "middle")
    dy = (UY[i] < -0.3) ? -14 : 4
    printf "<text class=\"family-name\" x=\"%s\" y=\"%s\" text-anchor=\"%s\" font-weight=\"bold\">%s</text>\n", fmt(lx), fmt(ly + dy), anchor, esc(fam[i]) > out
    printf "<text class=\"family-state\" x=\"%s\" y=\"%s\" text-anchor=\"%s\" fill=\"%s\">%s</text>\n", fmt(lx), fmt(ly + dy + 14), anchor, SC, esc(lab) > out
    print "</g>" > out
  }

  # The legend: one sample of each look, in its own classes (never spoke- or point-).
  print "<g class=\"legend\">" > out
  legend(out, 1, "met", "met: its weakest counted dimension meets its target")
  legend(out, 2, "below", "below: short of its target")
  legend(out, 3, "hollow", "hollow: no fresh reading, which counts as not met")
  legend(out, 4, "advise-only", "advise only: shown, not counted")
  legend(out, 5, "not-applied", "not applied: did not apply lately")
  legend(out, 6, "none-chosen", "none chosen: nothing in the family is enforced or advised")
  printf "<path class=\"legend-overridden\" d=\"M 432 646 l 6 6 l -6 6 l -6 -6 Z\" fill=\"none\" stroke=\"#b36b00\" stroke-width=\"2\"/>\n" > out
  print "<text x=\"450\" y=\"656\">a target in the family is looser than the registry's</text>" > out
  print "</g>" > out
  print "</svg>" > out
  close(out)
  print out
}
function legend(out, n, st, text,   col, row, x, y) {
  style(st)
  col = (n - 1) % 2; row = int((n - 1) / 2)
  x = 40 + col * 380; y = 590 + row * 22
  if (n == 6) { x = 40; y = 656 }
  printf "<line class=\"legend-%s\" x1=\"%d\" y1=\"%d\" x2=\"%d\" y2=\"%d\" stroke=\"%s\" stroke-width=\"%s\" stroke-dasharray=\"%s\" stroke-linecap=\"round\"/>\n", st, x, y - 4, x + 30, y - 4, SC, SW, SD > out
  printf "<text x=\"%d\" y=\"%d\">%s</text>\n", x + 38, y, text > out
}

# --- a family's drill-down ------------------------------------------------------------------
function drill(f,   out, X0, BW, TOP, RH, n, m, h, y, k, st, adv, ovr, was, det, w, cls, line) {
  out = OUT "/family-" fam[f] ".svg"
  X0 = 260; BW = 380; TOP = 96; RH = 58
  n = nd[f]; m = nn[f]
  h = TOP + n * RH + (n == 0 ? 28 : 0) + (m > 0 ? 24 + m * 20 : 0) + 24
  header(out, 760, h)
  printf "<title>Sparkle profile: %s</title>\n", esc(fam[f]) > out
  printf "<text class=\"title\" x=\"20\" y=\"28\" font-size=\"16\" font-weight=\"bold\">%s</text>\n", esc(fam[f]) > out
  line = "Family: " words(fstate[f]) (fdist[f] == "-" ? "" : (fstate[f] == "hollow" ? ", fresh ones at " : ", distance ") fdist[f]) (fby[f] == "-" ? "" : ", decided by " fby[f])
  printf "<text class=\"family-state\" x=\"20\" y=\"50\">%s</text>\n", esc(line) > out
  print "<text class=\"hint\" x=\"20\" y=\"70\" font-size=\"11\" fill=\"#555555\">Each bar is one dimension's distance from today's target; the tick at its end is the target (1.00 is met). Pale bars are shown, not counted.</text>" > out
  y = TOP
  if (n == 0) {
    printf "<text class=\"none-chosen\" x=\"20\" y=\"%d\" fill=\"#777777\">None chosen: no dimension in this family is enforced or advised.</text>\n", y + 12 > out
    y += 28
  }
  for (k = 1; k <= n; k++) {
    st = dstate[f, k]; style(st)
    adv = flag(dflags[f, k], "advise"); ovr = flag(dflags[f, k], "overridden"); was = flag(dflags[f, k], "threshold-was")
    cls = st (adv != "" ? " advise" : "")
    printf "<g class=\"dimension\" data-dimension=\"%s\" data-state=\"%s\">\n", esc(did[f, k]), st > out
    printf "<title>%s: %s%s</title>\n", esc(did[f, k]), words(st), (ddist[f, k] == "-" ? "" : ", " ddist[f, k]) > out
    printf "<text class=\"dimension-id\" x=\"20\" y=\"%d\" font-weight=\"bold\">%s</text>\n", y + 12, esc(did[f, k]) > out
    printf "<text class=\"dimension-mode\" x=\"20\" y=\"%d\" font-size=\"11\" fill=\"#555555\">%s, %s</text>\n", y + 26, dmode[f, k], words(st) > out
    printf "<rect class=\"track\" x=\"%d\" y=\"%d\" width=\"%d\" height=\"14\" fill=\"#f2f2f2\"/>\n", X0, y, BW > out
    if (st == "met" || st == "below") {
      w = (ddist[f, k] == "-") ? 0 : ddist[f, k] * BW
      if (adv != "")
        printf "<rect class=\"bar bar-%s\" x=\"%d\" y=\"%d\" width=\"%s\" height=\"14\" fill=\"%s\" fill-opacity=\"0.35\" stroke=\"%s\" stroke-dasharray=\"1 3\"/>\n", cls, X0, y, fmt(w), SC, SC > out
      else
        printf "<rect class=\"bar bar-%s\" x=\"%d\" y=\"%d\" width=\"%s\" height=\"14\" fill=\"%s\" stroke=\"none\"/>\n", cls, X0, y, fmt(w), SC > out
    } else if (st == "hollow")
      printf "<rect class=\"bar bar-%s\" x=\"%d\" y=\"%d\" width=\"%d\" height=\"14\" fill=\"none\" stroke=\"%s\" stroke-width=\"%s\" stroke-dasharray=\"%s\"/>\n", cls, X0, y, BW, SC, SW, SD > out
    else
      printf "<line class=\"bar bar-%s\" x1=\"%d\" y1=\"%d\" x2=\"%d\" y2=\"%d\" stroke=\"%s\" stroke-width=\"%s\" stroke-dasharray=\"%s\"/>\n", cls, X0, y + 7, X0 + BW, y + 7, SC, SW, SD > out
    if (ovr != "") {
      printf "<line class=\"target target-overridden\" x1=\"%d\" y1=\"%d\" x2=\"%d\" y2=\"%d\" stroke=\"#b36b00\" stroke-width=\"2\" stroke-dasharray=\"3 2\"/>\n", X0 + BW, y - 4, X0 + BW, y + 18 > out
      printf "<text class=\"target-label\" x=\"%d\" y=\"%d\" text-anchor=\"end\" font-size=\"10\" fill=\"#b36b00\">target %s, looser than the registry's %s</text>\n", X0 + BW, y - 6, esc(dthr[f, k]), esc(ovr) > out
    } else
      printf "<line class=\"target\" x1=\"%d\" y1=\"%d\" x2=\"%d\" y2=\"%d\" stroke=\"#333333\" stroke-width=\"2\"/>\n", X0 + BW, y - 4, X0 + BW, y + 18 > out
    printf "<text class=\"distance\" x=\"%d\" y=\"%d\">%s</text>\n", X0 + BW + 10, y + 12, ddist[f, k] > out
    det = "measured " dmeas[f, k] "; target " dthr[f, k] "; from " dfrom[f, k]
    if (adv != "") det = det "; advise: shown, not counted"
    if (flag(dflags[f, k], "human-attested") != "") det = det "; human-attested"
    if (ovr != "") det = det "; target " dthr[f, k] " is looser than the registry's " ovr
    if (was != "") det = det "; target was " was " when measured"
    if (dnote[f, k] != "-") det = det "; " dnote[f, k]
    printf "<text class=\"detail\" x=\"20\" y=\"%d\" font-size=\"11\" fill=\"#333333\">%s</text>\n", y + 42, esc(det) > out
    print "</g>" > out
    y += RH
  }
  if (m > 0) {
    printf "<text class=\"na-heading\" x=\"20\" y=\"%d\" font-weight=\"bold\">Does not apply (n/a)</text>\n", y + 12 > out
    y += 24
    for (k = 1; k <= m; k++) {
      printf "<text class=\"na\" x=\"20\" y=\"%d\">%s: %s</text>\n", y + 12, esc(nid[f, k]), esc(nreason[f, k]) > out
      y += 20
    }
  }
  print "</svg>" > out
  close(out)
  print out
}
