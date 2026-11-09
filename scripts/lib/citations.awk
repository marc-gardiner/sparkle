# The line-citation grammar (ROADMAP.md Phase 82): how a doc or a comment points at lines of a
# file in the same repo. One reader, so scripts/line-cite-check.sh (which keeps line numbers out
# of lasting docs) and the grounding guard that comes after it (Phase 82's citation-guard.sh,
# which checks the line numbers in short-lived review findings) read the same tokens.
#
# A citation is one bare token, in Markdown prose or in any language's comment:
#
#   path:N        one line            commands/build.md:84
#   path:N-M      lines N to M        scripts/commit-guard.sh:120-134
#
#   - path is from the repo root, with no leading / (an absolute path is not this repo's) and no
#     ../ (a path from the doc's own folder is not read). A leading ./ is dropped.
#   - path is letters, digits and . _ - @ + /. A path with a space in it cannot be cited.
#   - the path's first segment must be a file or folder at the repo root. That is what keeps
#     localhost:8080, node:18, 10:30 and other colon-number text from reading as a citation.
#     It also means a typo in that first segment is not caught.
#   - N and M are whole numbers, N at least 1 and M not below N. Anything else is not a citation.
#   - the token stands on its own: the character before it is not a letter, digit or one of
#     . _ - @ + / : (so a URL's host:port and https://... paths are not read), and the character
#     after it is not a letter, digit or _. Backticks, brackets, quotes, commas and a full stop
#     around it are fine. `path:N:col` reads as path:N.
#   - not read: a list (path:3,7 reads as path:3), a GitHub #L12 fragment, a ${VAR}/path prefix.
#
# Input: `git grep -n` lines, "file:line:text". A file name holding a colon is not supported.
# -v roots=<file>: the repo root's entries, one per line.
# Output, one line per citation: citing-file TAB citing-line TAB path TAB N TAB M
BEGIN {
  while ((getline r < roots) > 0) { sub(/\r$/, "", r); if (r != "") root[r] = 1 }
  close(roots)
  re = "[-A-Za-z0-9_.@+/]+:[0-9]+(-[0-9]+)?"
}
{
  sub(/\r$/, "")
  i = index($0, ":"); if (!i) next
  cf = substr($0, 1, i - 1); rest = substr($0, i + 1)
  j = index(rest, ":"); if (!j) next
  cl = substr(rest, 1, j - 1); s = substr(rest, j + 1)
  if (cl !~ /^[0-9]+$/) next
  prev = ""
  while (match(s, re)) {
    tok = substr(s, RSTART, RLENGTH)
    pre = (RSTART > 1) ? substr(s, RSTART - 1, 1) : prev
    post = substr(s, RSTART + RLENGTH, 1)
    prev = substr(tok, length(tok), 1)
    s = substr(s, RSTART + RLENGTH)
    if (pre ~ /[-A-Za-z0-9_.@+\/:]/) continue
    if (post ~ /[A-Za-z0-9_]/) continue
    match(tok, /:[0-9]+(-[0-9]+)?$/)
    p = substr(tok, 1, RSTART - 1); nums = substr(tok, RSTART + 1)
    n = nums; m = nums
    k = index(nums, "-"); if (k) { n = substr(nums, 1, k - 1); m = substr(nums, k + 1) }
    n += 0; m += 0
    if (n < 1 || m < n) continue
    while (substr(p, 1, 2) == "./") p = substr(p, 3)
    if (p ~ /\/$/ || p ~ /\/\// || p ~ /(^|\/)\.\.?(\/|$)/) continue
    # An absolute path's first segment is "", which is never a root entry.
    seg = p; k = index(seg, "/"); if (k) seg = substr(seg, 1, k - 1)
    if (!(seg in root)) continue
    printf "%s\t%s\t%s\t%d\t%d\n", cf, cl, p, n, m
  }
}
