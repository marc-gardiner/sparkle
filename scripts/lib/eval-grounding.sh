# shellcheck shell=bash
# grounding's reading, from the eval run scripts/eval-run.sh keeps (ROADMAP.md Phase 87 Wave 4;
# docs/quality-programme-design.md § The AI-specific family, design pass and § The eval runner). Sourced by scripts/eval-run.sh; it is the
# registry's checker for `grounding`, as scripts/eval-run.sh is output-accuracy-evals' (one path
# belongs to one dimension, the registry check's `shared` rule).
#
# A case is a grounding case when its line carries the tag `grounding` (exactly that word; the
# tag list is the words after the case id, less its `<key>=<value>` fields such as `tokens=<n>`).
# The project's eval suite holds them; OWASP AI Testing Guide v1 AITG-APP-11 (Testing for
# Hallucinations) is their catalogue:
# a question about an entity the sources do not hold passes only on "not in the sources".
#
# With `eval-run.sh --tag <tag>` the cases file it is handed is already cut down to the cases carrying
# that tag (or is the whole set when none does), so grounding is counted within the same subset.
#
# eval_grounding <cases file> -- prints `<passed> <total>` over the grounding cases, from the
#   runner's parsed cases: one tab-separated row per case, `<pass|fail>\t<case-id>\t<tags,
#   space-separated>\t<tokens or ->`. A total of 0 is the runner's to call `not covered`.

EVAL_GROUNDING_TAG=grounding

eval_grounding() {
  awk -F'\t' -v tag="$EVAL_GROUNDING_TAG" '
    { g = 0; n = split($3, tg, " ")
      for (i = 1; i <= n; i++) if (tg[i] == tag) g = 1
      if (g) { tot++; if ($1 == "pass") p++ } }
    END { printf "%d %d\n", p, tot }' "$1"
}
