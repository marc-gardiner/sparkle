# shellcheck shell=bash
# shellcheck disable=SC2034  # N, P, TOK and WHY are read by the scripts that source this file
# Sourced, not run. The eval case-line format and its one parser, read by scripts/eval-run.sh (a
# phase's check) and scripts/eval-nightly.sh (the nightly run), so the two cannot disagree about
# which lines are cases. The format (docs/quality-programme-design.md § The AI-specific family, design pass):
#   pass|fail <case-id> [<tag>...] [<key>=<value>...]
# One field is defined, `tokens=<whole number>`, once per line; another is kept in the raw lines
# and read by nothing yet. A case id appears once.
#
# eval_parse_cases <lines file> <cases file> -- the command's lines as cases, one tab-separated row
# each (verdict, case id, tags, tokens or -), into <cases file>. Sets N (cases), P (passed) and TOK
# (the token sum, or empty when a line has none); or returns 1 with WHY, naming the line.
eval_parse_cases() {
  local res kind n v
  WHY=""
  res=$(awk -v out="$2" '
    function bad(why) { printf "BAD\t%d\t%s\t%s\n", NR, why, substr($0, 1, 60); exit }
    { sub(/\r$/, "") }
    {
      k = split($0, w, /[ \t]+/)
      if (w[1] == "") { for (i = 1; i < k; i++) w[i] = w[i + 1]; k-- }
      if (k >= 1 && w[k] == "") k--
      if (k < 2 || (w[1] != "pass" && w[1] != "fail")) bad("not `pass|fail <case-id> [<tag>...]`")
      if (w[2] !~ /^[A-Za-z0-9][A-Za-z0-9._:\/-]*$/) bad("the case id is not letters, digits and . _ : / -")
      if (w[2] in seen) bad("case " w[2] " appears twice")
      seen[w[2]] = 1
      tags = ""; tk = "-"
      for (i = 3; i <= k; i++) {
        if (w[i] ~ /=/) {
          # A field, never a tag. tokens is the one defined; another is kept in the raw lines
          # and read by nothing yet.
          if (w[i] !~ /^[A-Za-z][A-Za-z0-9_]*=[^=]+$/) bad("a field is not <key>=<value>")
          if (w[i] ~ /^tokens=/) {
            if (w[i] !~ /^tokens=[0-9]+$/) bad("tokens= takes a whole number")
            if (tk != "-") bad("tokens= appears twice")
            tk = substr(w[i], 8) + 0
          }
        } else if (w[i] ~ /^[A-Za-z0-9][A-Za-z0-9._-]*$/) tags = tags (tags == "" ? "" : " ") w[i]
        else bad("a tag is not letters, digits and . _ -")
      }
      printf "%s\t%s\t%s\t%s\n", w[1], w[2], tags, tk > out
      n++; if (w[1] == "pass") p++
      if (tk == "-") notk = 1; else tok += tk
    }
    END { printf "OK\t%d\t%d\t%s\n", n, p, (notk || n == 0 ? "" : tok) }' "$1")
  case "$res" in
    BAD*)
      IFS=$'\t' read -r _ n kind v <<< "$res"
      WHY="line $n of the eval command's output is not a case line ($kind): '$v'"; return 1 ;;
  esac
  IFS=$'\t' read -r _ N P TOK <<< "$res"
  [ "$N" -gt 0 ] || { WHY="the eval command printed no case lines"; return 1; }
}
