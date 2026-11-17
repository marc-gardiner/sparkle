# shellcheck shell=bash
# Apdex's target T, read from latency's standard (ROADMAP.md Phase 87, Wave 3a;
# docs/quality-programme-design.md § Latency, read from a declared command). Sourced, not run. scripts/latency-apdex.sh reads T
# with it, and scripts/quality-topology-check.sh (its `apdex-target` check) refuses a standard it cannot read, so the
# two cannot disagree about what T is.
#
# The rule: the standard names T exactly once, as `T=<whole number>ms`, with the number above
# 0 and nothing but a non-word character (or the start or end) on either side. The registry's
# default, "Apdex Technical Specification 1.1 (service, T=300ms); Core Web Vitals ...", reads
# 300; a project writes `standard: "Apdex T=500ms"`. Seconds (`T=0.3s`) are not read: the
# command prints milliseconds, so T is in milliseconds too.

# apdex_t <standard> -- prints T in milliseconds and returns 0, or sets APDEX_T_ERR and returns 1.
# shellcheck disable=SC2034  # APDEX_T_ERR is read by the scripts that source this file
apdex_t() {
  local s="$1" n=0 t="" rest
  APDEX_T_ERR=""
  rest="$s"
  while [[ "$rest" =~ (^|[^A-Za-z0-9_])T=([0-9]+)ms([^A-Za-z0-9_]|$) ]]; do
    n=$((n + 1)); t="${BASH_REMATCH[2]}"
    rest="${rest#*"${BASH_REMATCH[0]}"}"
  done
  if [ "$n" -eq 0 ]; then
    APDEX_T_ERR="the standard '$s' names no Apdex target: write it as T=<whole number>ms, e.g. \"Apdex T=300ms\""
    return 1
  fi
  if [ "$n" -gt 1 ]; then
    APDEX_T_ERR="the standard '$s' names T $n times: name it once, as T=<whole number>ms"
    return 1
  fi
  t=$((10#$t))
  if [ "$t" -lt 1 ]; then
    APDEX_T_ERR="the standard '$s' sets T=0ms: T is a response time above 0"
    return 1
  fi
  printf '%s\n' "$t"
}
