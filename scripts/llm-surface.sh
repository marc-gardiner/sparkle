#!/usr/bin/env bash
# Does this phase touch an LLM or agent surface? If so, the standards agent loads
# context/api-llm-requirements.md (the OWASP Top 10 for LLM Applications checklist).
#
# Usage: llm-surface.sh [--task <task-file>] [<changed-file>...]
#
#   Exit 0  yes: prints "llm-surface: yes — ..." and one line per signal (file:line, kind, text)
#   Exit 1  no:  prints one "llm-surface: no — ..." line saying what was checked
#   Exit 2  usage error. The caller loads the checklist anyway (fail closed, below)
#
# The answer is a fact about the changed files or the task file, never the agent's judgment
# (ROADMAP.md Phase 87; docs/nfr-quality-dimensions-design.md § 7 D3, accepted in
# docs/quality-programme-design.md § 11). Five kinds of signal, any one is enough:
#
#   sdk-import    a changed code file imports a known LLM or agent SDK (by language, below)
#   llm-endpoint  a changed code file names a hosted LLM endpoint (raw HTTP, no SDK)
#   tool-loop     a changed code file drives a model's tool calls (offers tools, reads the
#                 stop reason, sends a tool result back)
#   declared      the task file says `LLM Integration: Yes` (context/stages/spec.md § 6)
#   uncertain     the task file named by --task could not be read. LLM security is a security
#                 dimension, and those fail closed: when the surface is uncertain, the check
#                 runs (docs/quality-programme-design.md § 7)
#
# It is a heuristic, and on purpose: the patterns are a list a test exercises
# (tests/scripts/llm-surface.test.sh), and every answer, yes or no, prints why, so a miss or a
# false alarm is visible in the review that followed it. Revisit the list only if the
# benchmark shows a real false rate. Documentation files (.md .markdown .rst .txt .adoc) are
# skipped: a README that quotes `import anthropic` is not an LLM call. A changed file that no
# longer exists (deleted in the phase) is counted and skipped.
#
# No override flag, per scripts/commit-guard.sh.

set -o pipefail

usage() { echo "llm-surface: usage: llm-surface.sh [--task <task-file>] [<changed-file>...]" >&2; exit 2; }

TASK=""
FILES=()
while [ "$#" -gt 0 ]; do
  case "$1" in
    --task) [ "$#" -ge 2 ] && [ -n "$2" ] || usage; TASK="$2"; shift 2 ;;
    --) shift; FILES+=("$@"); break ;;
    -*) usage ;;
    *) FILES+=("$1"); shift ;;
  esac
done
[ -n "$TASK" ] || [ "${#FILES[@]}" -gt 0 ] || usage

# --- the patterns (POSIX ERE, grep -E) --------------------------------------
# The end of an identifier, since ERE has no \b everywhere this runs. No start boundary: a
# name that ends in tool_choice (default_tool_choice) is still a tool choice.
E='([^A-Za-z0-9_]|$)'

SDK_IMPORT=(
  # Python: import X / from X import ..., X a known SDK or framework, then a word end.
  '^[[:space:]]*(from|import)[[:space:]]+(anthropic|openai|mistralai|cohere|ollama|groq|litellm|langchain[A-Za-z0-9_]*|langgraph|llama_index|crewai|autogen[A-Za-z0-9_]*|semantic_kernel|claude_agent_sdk|claude_code_sdk|pydantic_ai|smolagents|dspy|haystack|vertexai|google\.generativeai|google\.genai|mcp)([[:space:].,]|$)'
  '^[[:space:]]*from[[:space:]]+google[[:space:]]+import[[:space:]]+(genai|generativeai)'
  # JavaScript / TypeScript: from '...', require('...'), import('...'), import '...'.
  "(from|require\\(|import\\(|import)[[:space:]]*['\"](@anthropic-ai/[^'\"]+|openai(/[^'\"]*)?|@openai/[^'\"]+|@google/generative-ai|@google/genai|@mistralai/[^'\"]+|cohere-ai|ollama(/[^'\"]*)?|groq-sdk|langchain(/[^'\"]*)?|@langchain/[^'\"]+|llamaindex|ai|@ai-sdk/[^'\"]+|@aws-sdk/client-bedrock-runtime|@azure/openai|@modelcontextprotocol/sdk(/[^'\"]*)?)['\"]"
  # Go: the module path inside an import block or line.
  '"(github\.com/anthropics/anthropic-sdk-go|github\.com/openai/openai-go|github\.com/sashabaranov/go-openai|github\.com/tmc/langchaingo|google\.golang\.org/genai|github\.com/google/generative-ai-go|github\.com/mark3labs/mcp-go|github\.com/modelcontextprotocol/go-sdk)(/[^"]*)?"'
  # Java / Kotlin.
  '^[[:space:]]*import[[:space:]]+(com\.anthropic|com\.openai|com\.theokanning\.openai|dev\.langchain4j|org\.springframework\.ai|com\.google\.genai|io\.modelcontextprotocol)\.'
  # C#.
  '^[[:space:]]*using[[:space:]]+(Anthropic|OpenAI|Azure\.AI\.OpenAI|Microsoft\.SemanticKernel|Microsoft\.Extensions\.AI|ModelContextProtocol)([[:space:].;]|$)'
  # Ruby.
  "^[[:space:]]*require[[:space:]]+['\"](anthropic|openai|ruby_llm|langchain)['\"]"
  # Rust.
  '^[[:space:]]*use[[:space:]]+async_openai::'
)

LLM_ENDPOINT=(
  'api\.anthropic\.com|api\.openai\.com|openai\.azure\.com|generativelanguage\.googleapis\.com|bedrock-runtime|api\.mistral\.ai|api\.cohere\.(ai|com)|api\.groq\.com'
)

# Code that drives a model's tool calls: offering tools, reading the model's stop reason, or
# sending a tool result back. Not a bare `tool_use` or `tool_calls` word: code that only
# reads a saved transcript (templates/claude_transcript_to_md.py) is full of those and calls
# no model.
TOOL_LOOP=(
  "stop_reason.{0,40}['\"]tool_use['\"]"
  "finish_reason.{0,40}['\"]tool_calls['\"]"
  "(tool_choice|toolChoice)${E}"
  "\\.(tool_calls|toolCalls)${E}"
  "role['\"]?[[:space:]]*[:=][[:space:]]*['\"]tool['\"]"
)

# --- the scan ---------------------------------------------------------------

hits=()
checked=0; docs=0; missing=0

# scan <file> <kind> <pattern>... -- one hit line per matching line.
scan() {
  local f="$1" kind="$2" line; shift 2
  local args=() p
  for p in "$@"; do args+=(-e "$p"); done
  while IFS= read -r line; do
    hits+=("  $f:${line%%:*}  $kind  $(printf '%s' "${line#*:}" | sed 's/^[[:space:]]*//' | cut -c1-120)")
  done < <(grep -nIE "${args[@]}" -- "$f" 2>/dev/null)
}

for f in "${FILES[@]}"; do
  if [ ! -f "$f" ]; then missing=$((missing + 1)); continue; fi
  case "$f" in
    *.md|*.MD|*.markdown|*.rst|*.txt|*.adoc) docs=$((docs + 1)); continue ;;
  esac
  checked=$((checked + 1))
  scan "$f" sdk-import "${SDK_IMPORT[@]}"
  scan "$f" llm-endpoint "${LLM_ENDPOINT[@]}"
  scan "$f" tool-loop "${TOOL_LOOP[@]}"
done

task_note=""
if [ -n "$TASK" ]; then
  if [ ! -f "$TASK" ] || [ ! -r "$TASK" ]; then
    # Fail closed: an unread task file may declare the surface the scan cannot see.
    hits+=("  $TASK  uncertain  task file not found or unreadable, so the declared surface is unknown")
  else
    while IFS= read -r line; do
      hits+=("  $TASK:${line%%:*}  declared  $(printf '%s' "${line#*:}" | sed 's/^[[:space:]]*//' | cut -c1-120)")
    done < <(grep -niE '^[[:space:]]*([-*][[:space:]]+)?(\*\*)?LLM Integration(\*\*)?[[:space:]]*:(\*\*)?[[:space:]]*yes([^A-Za-z]|$)' -- "$TASK" 2>/dev/null)
    [ "${#hits[@]}" -gt 0 ] || task_note="; the task file does not declare LLM Integration: Yes"
  fi
else
  task_note="; no task file given"
fi

counts="$checked files checked, $docs skipped as docs, $missing not found"
if [ "${#hits[@]}" -gt 0 ]; then
  echo "llm-surface: yes — ${#hits[@]} signal(s); $counts"
  printf '%s\n' "${hits[@]}"
  exit 0
fi
echo "llm-surface: no — $counts; no LLM or agent SDK import, LLM endpoint or tool-calling loop$task_note"
exit 1
