#!/usr/bin/env bash
# Reports how much of a Sparkle file is still its template.
#
# The problem this exists for: a Sparkle file scaffolded by /sparkle:ignite is
# read by agents as ambient context, and an unfilled `**Uptime Target**: [SLA,
# e.g., 99.9%]` looks exactly like a decision. A reader cannot tell "nobody
# assessed this" from "this has no requirement" — opposite facts, identical
# rendering. agents/c4-context-agent.md:73 already works around it by hand
# ("If product.md ... contains template placeholders, note this"); this is that
# workaround as a check, for every consumer rather than one.
#
# Usage:
#   placeholder-scan.sh <sparkle-file> [template]
#     <sparkle-file>  e.g. .sparkle/product.md
#     [template]     defaults to templates/<basename>-template.md alongside this
#                    script's repo root
#
# Advisory by design — this reports drift from a *starting point*, and a project
# legitimately leaves sections unfilled for a long time. /sparkle:doctor prints
# it; nothing blocks on it. That is why it has no override flag: there is
# nothing to override.
#
# Exit 0 = fully filled in, 1 = unfilled content found, 2 = usage/error.
#
# METHOD, and why it is not a regex for brackets: a line counts as unfilled only
# when it is byte-identical to a line in the template AND carries a bracketed
# placeholder. Comparing against the template is what removes the false
# positives — a project's own prose may legitimately contain brackets, and only
# an unedited template line is evidence that nobody has been here.

set -uo pipefail

SCRIPT_DIR=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$SCRIPT_DIR/.." && pwd)

die() { printf 'placeholder-scan: %s\n' "$1" >&2; exit 2; }

FILE="${1:-}"
case "$FILE" in
  -*) die "unknown flag '$FILE' — this check is advisory and has no flags" ;;
  "") die "usage: placeholder-scan.sh <sparkle-file> [template]" ;;
esac
[ $# -le 2 ] || die "too many arguments (got $#, expected at most 2)"
[ -f "$FILE" ] || die "file not found: $FILE"

TEMPLATE="${2:-}"
if [ -z "$TEMPLATE" ]; then
  base=$(basename "$FILE"); base="${base%.md}"
  TEMPLATE="$ROOT/templates/${base}-template.md"
fi
[ -f "$TEMPLATE" ] || die "template not found: $TEMPLATE (pass one explicitly)"

# strip_comments <file> — for every line with anything left once HTML comments
# are removed, prints "<visible text><US><original line>" (US = \037).
# Commented exemplars are instructions, not unfilled content; counting them
# would report a file as empty precisely because it correctly hid its
# placeholders.
#
# The visible text and the original line are kept APART on purpose. A line
# carrying an inline comment — `**Journey ID**: [journey-id]  <!-- kebab-case -->`,
# straight from templates/journey-template.md — used to be dropped whole by a
# `<!--.*-->` rule, so its placeholder was never counted and an unfilled
# journey's ID read as filled (bug hunt 2026-09-27, BUG-78). The placeholder
# test reads the visible part; the template comparison reads the original,
# because that is the byte-identical line the template carries.
strip_comments() {
  awk '
    { line = $0; out = ""
      while (line != "") {
        if (inc) { i = index(line, "-->"); if (!i) { line = ""; break }; line = substr(line, i + 3); inc = 0 }
        else     { i = index(line, "<!--"); if (!i) { out = out line; line = ""; break }; out = out substr(line, 1, i - 1); line = substr(line, i + 4); inc = 1 }
      }
      if (out ~ /[^ \t\r]/) printf "%s\037%s\n", out, $0
    }
  ' "$1"
}

# has_placeholder — a [bracketed] span not immediately followed by "(", so a
# markdown link [text](url) is not mistaken for one.
has_placeholder() {
  # `([^(]|$)` — NOT `(\(|$|[^(])`, whose first alternative was the very `(`
  # the comment above says to exclude, so the group matched anything and a
  # plain markdown link was reported as an unfilled placeholder (BUG-09,
  # ROADMAP.md Phase 54).
  printf '%s' "$1" | grep -qE '\[[^]]+\]([^(]|$)'
}

# Comments are stripped from the TARGET but never from the TEMPLATE. The two
# files play different roles: the template is a catalogue of what placeholder
# text looks like — commented or not, an exemplar is still an exemplar — while
# in the target a commented line is inert. Stripping both ways meant a project
# that uncommented a field and never filled it in reported clean, which is the
# one state this check most needs to catch.
TPL_LINES=$(mktemp "${TMPDIR:-/tmp}/pscan.XXXXXX")
trap 'rm -f "$TPL_LINES"' EXIT
sed -E 's/[[:space:]]+$//' "$TEMPLATE" | grep -v '^[[:space:]]*$' | sort -u > "$TPL_LINES"

# `--` is load-bearing: a markdown list item starts with "-", which grep would
# otherwise parse as a flag and abort on.
in_template() { grep -qxF -- "$1" "$TPL_LINES"; }

unfilled=0
unassessed=0
section=""
declare -a REPORT

US=$'\037'
while IFS= read -r pair; do
  visible="${pair%%"$US"*}"
  raw="${pair#*"$US"}"
  line="${raw%"${raw##*[![:space:]]}"}"
  case "$line" in
    '#'*)
      section="$line"
      while [ "${section#\#}" != "$section" ]; do section="${section#\#}"; done
      section="${section# }"
      ;;
  esac

  # An explicitly-declared "not assessed" group is the GOOD state — it is a
  # recorded fact, not a gap. Counted separately so the two never blur.
  if [ "$line" = "**Assessed**: no" ]; then
    unassessed=$((unassessed + 1))
    continue
  fi

  has_placeholder "$visible" || continue
  in_template "$line" || continue
  unfilled=$((unfilled + 1))
  REPORT+=("${section:-(top)}|$line")
done < <(strip_comments "$FILE")

echo "placeholder-scan: file=$FILE template=$TEMPLATE"
if [ "$unfilled" -gt 0 ]; then
  echo "VERDICT: $unfilled unfilled template line(s)"
  prev=""
  for entry in ${REPORT[@]+"${REPORT[@]}"}; do
    sec="${entry%%|*}"; txt="${entry#*|}"
    [ "$sec" != "$prev" ] && { echo "  § $sec"; prev="$sec"; }
    echo "      $txt"
  done
else
  echo "VERDICT: no unfilled template lines"
fi
[ "$unassessed" -gt 0 ] && echo "  ($unassessed group(s) explicitly marked '**Assessed**: no' — recorded, not missing)"

[ "$unfilled" -gt 0 ] && exit 1
exit 0
