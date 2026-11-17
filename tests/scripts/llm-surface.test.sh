#!/usr/bin/env bash
# Tests for scripts/llm-surface.sh (ROADMAP.md Phase 87, Wave 1b item 1) -- does this phase
# touch an LLM or agent surface, so the standards agent must load
# context/api-llm-requirements.md?
#
# The property worth pinning: the answer is a fact about the changed files (an SDK import, an
# LLM endpoint, a tool-calling loop) or the task file's declared `LLM Integration: Yes`, and
# every answer, yes or no, prints one line saying why. Each pattern family has a case that
# fires and a near-miss control that must not.

# shellcheck source=../lib/assert.sh
. "$ASSERT"

GUARD="$(cd "$(dirname "$ASSERT")/../.." && pwd)/scripts/llm-surface.sh"

# src <relpath> <content> -- writes one file under a fresh dir, prints its path.
src() {
  local d
  d=$(mktemp -d "$TEST_TMP/src.XXXXXX")
  mkdir -p "$d/$(dirname "$1")"
  printf '%s\n' "$2" > "$d/$1"
  printf '%s' "$d/$1"
}

# fires <case name> <kind> <relpath> <content> -- the file alone must resolve to yes.
fires() {
  t "$1"
    f=$(src "$3" "$4")
    run_guard "$f"
    expect_exit 0
    expect_out "llm-surface: yes"
    expect_out "$2"
}

# quiet <case name> <relpath> <content> -- the file alone must resolve to no.
quiet() {
  t "$1"
    f=$(src "$2" "$3")
    run_guard "$f"
    expect_exit 1
    expect_out "llm-surface: no"
}

# --- usage -----------------------------------------------------------------

t "usage: no arguments is a usage error"
  run_guard
  expect_exit 2
  expect_out "usage"

t "usage: --task with no path is a usage error"
  run_guard --task
  expect_exit 2

t "usage: an unknown flag is a usage error, not a file to check"
  run_guard --nope
  expect_exit 2

# --- sdk-import, by language -----------------------------------------------

fires "python: import anthropic"                 sdk-import app/chat.py 'import anthropic'
fires "python: from openai import OpenAI"        sdk-import app/chat.py 'from openai import OpenAI'
fires "python: from google import genai"         sdk-import app/chat.py 'from google import genai'
fires "python: langchain submodule"              sdk-import app/chain.py 'from langchain_core.messages import HumanMessage'
fires "python: an MCP client (stdio_client)"     sdk-import app/cli.py 'from mcp.client.stdio import stdio_client'
fires "python: an MCP ClientSession"             sdk-import app/cli.py 'from mcp import ClientSession, StdioServerParameters'
fires "python: an MCP server file that also imports anthropic" sdk-import app/agent.py $'from mcp.server.fastmcp import FastMCP
import anthropic'
fires "js: an MCP client import"                 sdk-import src/cli.ts "import { Client } from '@modelcontextprotocol/sdk/client/index.js';"
fires "csharp: using ModelContextProtocol.Client" sdk-import src/Cli.cs 'using ModelContextProtocol.Client;'
fires "java: an MCP client import"               sdk-import src/Cli.java 'import io.modelcontextprotocol.client.McpClient;'
fires "go: mcp-go client"                        sdk-import cmd/cli.go '	"github.com/mark3labs/mcp-go/client"'
fires "python: Claude Agent SDK"                 sdk-import app/agent.py 'from claude_agent_sdk import query'
fires "js: default import of @anthropic-ai/sdk"  sdk-import src/chat.ts "import Anthropic from '@anthropic-ai/sdk';"
fires "js: require(\"openai\")"                  sdk-import src/chat.js 'const OpenAI = require("openai");'
fires "js: Vercel AI SDK, bare 'ai'"             sdk-import src/chat.ts "import { generateText } from 'ai';"
fires "js: @langchain scoped package"            sdk-import src/chain.ts "import { ChatAnthropic } from '@langchain/anthropic';"
fires "go: anthropic-sdk-go"                     sdk-import cmd/chat.go '	"github.com/anthropics/anthropic-sdk-go"'
fires "java: com.anthropic"                      sdk-import src/Chat.java 'import com.anthropic.client.AnthropicClient;'
fires "csharp: using OpenAI"                     sdk-import src/Chat.cs 'using OpenAI.Chat;'
fires "ruby: require 'anthropic'"                sdk-import lib/chat.rb "require 'anthropic'"

quiet "control: python MCP server (FastMCP) calls no model"  app/srv.py 'from mcp.server.fastmcp import FastMCP'
quiet "control: python low-level MCP server"            app/srv.py 'from mcp.server import Server'
quiet "control: python mcp types only"                  app/srv.py 'from mcp import types'
quiet "control: js MCP server import"                   src/srv.ts "import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';"
quiet "control: csharp MCP server"                      src/Srv.cs 'using ModelContextProtocol.Server;'
quiet "control: java MCP server"                        src/Srv.java 'import io.modelcontextprotocol.server.McpServer;'
quiet "control: go mcp-go server"                       cmd/srv.go '	"github.com/mark3labs/mcp-go/server"'
quiet "control: python import of an unrelated module"   app/x.py 'import os'
quiet "control: python module that only starts with the SDK name" app/x.py 'import openai_helpers'
quiet "control: python module 'anthropical'"            app/x.py 'from anthropical import thing'
quiet "control: js relative import of ./ai"             src/x.ts "import { run } from './ai';"
quiet "control: js package that starts with 'ai'"      src/x.ts "import aim from 'aim';"
quiet "control: go import of an unrelated module"       cmd/x.go '	"github.com/spf13/cobra"'

# --- sdk-import, the supported stacks (.NET/C#, TypeScript/JavaScript on Node and Bun with Vue,
# Python; README.md § Honest Limits). Each new pattern has a case that fires and a near miss.

fires "csharp: using Anthropic (the official SDK)"       sdk-import src/Chat.cs 'using Anthropic;'
fires "csharp: global using"                             sdk-import src/GlobalUsings.cs 'global using Anthropic.Models.Messages;'
fires "csharp: using static"                             sdk-import src/Chat.cs 'using static OpenAI.Chat.ChatMessage;'
fires "csharp: a using alias"                            sdk-import src/Chat.cs 'using Ai = Microsoft.Extensions.AI;'
fires "csharp: Microsoft Agent Framework"                sdk-import src/Agent.cs 'using Microsoft.Agents.AI;'
fires "csharp: Semantic Kernel"                          sdk-import src/Agent.cs 'using Microsoft.SemanticKernel;'
fires "csharp: AWSSDK.BedrockRuntime"                    sdk-import src/Chat.cs 'using Amazon.BedrockRuntime;'
fires "csharp: AWSSDK.BedrockAgentCore"                  sdk-import src/Agent.cs 'using Amazon.BedrockAgentCore.Model;'
quiet "control: csharp using of an unrelated namespace"  src/X.cs 'using System.Text.Json;'
quiet "control: csharp global using of an unrelated namespace" src/GlobalUsings.cs 'global using System.Linq;'
quiet "control: csharp AgentCore control plane"          src/X.cs 'using Amazon.BedrockAgentCoreControl;'
quiet "control: csharp alias to a look-alike namespace"  src/X.cs 'using Ai = Microsoft.Extensions.AIHelpers;'
quiet "control: csharp namespace that only starts with Microsoft.Agents" src/X.cs 'using Microsoft.Agents.Builder;'
quiet "control: csharp using statement, not a directive" src/X.cs '        using var stream = File.OpenRead(path);'

fires "ts: @aws-sdk/client-bedrock-runtime"              sdk-import src/chat.ts 'import { BedrockRuntimeClient } from "@aws-sdk/client-bedrock-runtime";'
fires "ts: @aws-sdk/client-bedrock-agentcore"            sdk-import src/agent.ts 'import { BedrockAgentCoreClient } from "@aws-sdk/client-bedrock-agentcore";'
fires "ts: the AgentCore TypeScript SDK"                 sdk-import src/agent.ts "import { BedrockAgentCoreApp } from 'bedrock-agentcore/runtime';"
fires "ts: @langchain/langgraph"                         sdk-import src/graph.ts "import { StateGraph } from '@langchain/langgraph';"
fires "ts: Claude Agent SDK"                             sdk-import src/agent.ts "import { query } from '@anthropic-ai/claude-agent-sdk';"
fires "vue: a .vue file's script imports an SDK"         sdk-import src/Chat.vue "$(printf '<script setup lang="ts">\nimport OpenAI from %s;\n</script>' "'openai'")"
quiet "control: ts AgentCore control-plane client"       src/x.ts 'import { BedrockAgentCoreControlClient } from "@aws-sdk/client-bedrock-agentcore-control";'
quiet "control: ts a package that only starts with bedrock-agentcore" src/x.ts "import x from 'bedrock-agentcore-helpers';"
quiet "control: ts an unrelated @aws-sdk client"         src/x.ts 'import { S3Client } from "@aws-sdk/client-s3";'

fires "python: Bedrock AgentCore SDK"                    sdk-import app/agent.py 'from bedrock_agentcore import BedrockAgentCoreApp'
fires "python: Microsoft Agent Framework"                sdk-import app/agent.py 'from agent_framework import Agent'
quiet "control: python module that only starts with bedrock_agentcore" app/x.py 'from bedrock_agentcore_tools import deploy'
quiet "control: python module that only starts with agent_framework"   app/x.py 'import agent_frameworks'

# --- llm-endpoint ------------------------------------------------------------

fires "endpoint: raw HTTP to api.anthropic.com"   llm-endpoint src/x.ts 'await fetch("https://api.anthropic.com/v1/messages", opts);'
fires "endpoint: boto3 bedrock-runtime client"    llm-endpoint app/x.py 'client = boto3.client("bedrock-runtime")'
quiet "control: a non-LLM api host"               src/x.ts 'await fetch("https://api.github.com/repos");'
fires "endpoint: AgentCore data-plane host"       llm-endpoint app/x.py 'URL = "https://bedrock-agentcore.us-east-1.amazonaws.com/runtimes/arn/invocations"'
fires "endpoint: AgentCore host at the line end"  llm-endpoint app/x.py 'HOST = bedrock-agentcore'
quiet "control: AgentCore control-plane host"     app/x.py 'URL = "https://bedrock-agentcore-control.us-east-1.amazonaws.com/runtimes"'

# --- tool-loop -------------------------------------------------------------

fires "tool loop: stop_reason == tool_use"        tool-loop app/loop.py 'if resp.stop_reason == "tool_use":'
fires "tool loop: tool_calls on a message"        tool-loop app/loop.py 'for call in msg.tool_calls:'
fires "tool loop: toolChoice in a js call"        tool-loop src/loop.ts "  toolChoice: 'auto',"
fires "tool loop: tool_choice in a python call"   tool-loop app/loop.py '    tool_choice={"type": "auto"},'
fires "tool loop: finish_reason == tool_calls"    tool-loop app/loop.py "if choice.finish_reason == 'tool_calls':"
fires "tool loop: a tool result sent back"        tool-loop src/loop.ts "messages.push({ role: 'tool', content });"
quiet "control: an identifier that only starts with tool_choice" app/x.py 'tool_choices = load_menu()'
fires "tool loop: a name that ends in tool_choice" tool-loop app/loop.py 'default_tool_choice = "auto"'
quiet "control: a camelCase name that only contains toolCall" src/x.ts 'const toolCallable = true;'
# Code that only reads a saved transcript names tool_use / tool_calls and calls no model
# (a transcript reader is the real case these two come from).
quiet "control: transcript parsing checks a block type"  app/x.py 'if item.get("type") == "tool_use":'
quiet "control: transcript parsing builds a list"        app/x.py 'tool_calls = []'

# --- docs are not code -----------------------------------------------------

t "docs: a markdown file naming an SDK is skipped, and the skip is counted"
  f=$(src docs/README.md 'import anthropic')
  run_guard "$f"
  expect_exit 1
  expect_out "1 skipped as docs"

# --- the declared surface --------------------------------------------------

t "declared: the task file says LLM Integration: Yes"
  task=$(src .sparkle/tasks/t.md '- **LLM Integration**: Yes → Load api-llm-requirements.md during build')
  f=$(src app/x.py 'import os')
  run_guard --task "$task" "$f"
  expect_exit 0
  expect_out "llm-surface: yes"
  expect_out "declared"

t "declared: LLM Integration: No does not fire"
  task=$(src .sparkle/tasks/t.md '- **LLM Integration**: No')
  f=$(src app/x.py 'import os')
  run_guard --task "$task" "$f"
  expect_exit 1

t "declared: the spec template's [Yes/No] placeholder does not fire"
  task=$(src .sparkle/tasks/t.md '- **LLM Integration**: [Yes/No]')
  run_guard --task "$task"
  expect_exit 1

t "declared: the task file alone is enough input"
  task=$(src .sparkle/tasks/t.md '- **LLM Integration**: Yes')
  run_guard --task "$task"
  expect_exit 0
  expect_out "declared"

# LLM security is a security dimension, so an uncertain surface fails closed: the checklist
# loads (docs/quality-programme-design.md § When applies_when misfires).
t "declared: a missing task file fails closed: yes, marked uncertain"
  f=$(src app/x.py 'import os')
  run_guard --task "$TEST_TMP/nowhere/t.md" "$f"
  expect_exit 0
  expect_out "llm-surface: yes"
  expect_out "uncertain"
  expect_out "task file not found"

# --- the log line ----------------------------------------------------------

t "log: a yes names file:line of the signal"
  f=$(src app/chat.py "$(printf 'import os\nimport anthropic')")
  run_guard "$f"
  expect_exit 0
  expect_out "chat.py:2"
  expect_out "import anthropic"

t "log: a no says how many files it checked and what it looked for"
  a=$(src app/a.py 'import os')
  b=$(src app/b.py 'import sys')
  run_guard "$a" "$b"
  expect_exit 1
  expect_out "2 files checked"
  expect_out "no LLM or agent SDK import, LLM endpoint or tool-calling loop"

t "log: a changed file that no longer exists (deleted in the phase) is counted, not fatal"
  f=$(src app/a.py 'import os')
  run_guard "$f" "$TEST_TMP/gone.py"
  expect_exit 1
  expect_out "1 not found"

t "log: one signal among several files still resolves to yes"
  a=$(src app/a.py 'import os')
  b=$(src app/b.py 'from anthropic import Anthropic')
  run_guard "$a" "$b"
  expect_exit 0
  expect_out "b.py:1"
  expect_no_out "a.py:1"
