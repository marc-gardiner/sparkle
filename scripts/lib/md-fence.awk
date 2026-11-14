# The one rule for where a fenced code block starts and ends, shared by scripts/doc-accuracy.sh
# (both its awk programs) and scripts/docs-style-check.sh (prose.awk and fenced.awk). It is awk
# source, joined in front of each program; it is not run on its own.
#
# CommonMark: a fence is at least three backticks or tildes. It closes only on a fence of the same
# character, at least as long as the opener, with nothing after it. So a four-backtick block can
# show a three-backtick block inside it without ending early
# (https://spec.commonmark.org/0.31.2/#fenced-code-blocks).
#
#   fence_opens(line, maxindent)   1 when the line opens a fence indented at most maxindent spaces;
#                                  sets fch (the character), flen (its length) and finfo (the text
#                                  after the fence characters, the info string).
#   fence_closes(line, maxindent)  1 when the line closes the open fence.

function fence_indent(s) { return match(s, /[^ ]/) ? RSTART - 1 : length(s) }
function fence_opens(line, maxindent,   t) {
  if (fence_indent(line) > maxindent) return 0
  t = line; sub(/^ */, "", t)
  if (substr(t, 1, 3) != "```" && substr(t, 1, 3) != "~~~") return 0
  fch = substr(t, 1, 1)
  match(t, (fch == "`") ? "^`+" : "^~+")
  flen = RLENGTH; finfo = substr(t, flen + 1)
  return 1
}
function fence_closes(line, maxindent,   t) {
  if (fence_indent(line) > maxindent) return 0
  t = line; sub(/^ */, "", t)
  if (substr(t, 1, 3) != fch fch fch || t !~ /^(`+|~+)[ \t]*$/) return 0
  match(t, /^[`~]+/)
  return RLENGTH >= flen
}
