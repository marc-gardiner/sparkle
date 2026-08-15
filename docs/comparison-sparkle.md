# Deep Comparison: sparkle vs everything-claude-code vs GitHub spec-kit

**Agentic Coding Workflow Systems for AI-Assisted Development**

*Research Date: March 18, 2026*

---

## Table of Contents

1. [Executive Summary](#executive-summary)
2. [Project Overviews](#project-overviews)
3. [Comparison by Dimension](#comparison-by-dimension)
   - [3.1 Workflows & Commands](#31-workflows--commands)
   - [3.2 Agent Architecture](#32-agent-architecture)
   - [3.3 Context Optimization](#33-context-optimization)
   - [3.4 Memory & Persistence](#34-memory--persistence)
   - [3.5 TDD Enforcement](#35-tdd-enforcement)
   - [3.6 Complexity Routing](#36-complexity-routing)
   - [3.7 Interruption Recovery](#37-interruption-recovery)
   - [3.8 Security](#38-security)
   - [3.9 Cross-Platform Support](#39-cross-platform-support)
   - [3.10 Documentation & Onboarding](#310-documentation--onboarding)
   - [3.11 Extensibility](#311-extensibility)
   - [3.12 Continuous Learning](#312-continuous-learning)
4. [Industry Context](#industry-context)
5. [Key Findings Summary](#key-findings-summary)
6. [Sources](#sources)

---

## Executive Summary

**sparkle** (Sparkle), **everything-claude-code** (ECC), and **GitHub spec-kit** (SK) represent three fundamentally different philosophies for optimizing AI-assisted software development.

| Dimension | sparkle (Sparkle) | everything-claude-code (ECC) | GitHub spec-kit (SK) |
|-----------|--------------------------|------------------------------|----------------------|
| **Philosophy** | Structured process discipline | Breadth-first capability coverage | Specification as source of truth |
| **Commands** | 11 (lifecycle-focused) | 57 (domain-spanning) | 8 (spec pipeline) |
| **Agents** | 15 (tightly orchestrated) | 25 (loosely coupled) | 0 (agent-agnostic scaffold) |
| **Skills** | N/A (commands are the skills) | 108 (domain knowledge modules) | N/A (templates only) |
| **Rules** | Via standards.md + agent-rules | 50+ language-specific rule files | Via constitution.md |
| **Memory** | File-based Memory (project-scoped) | Session persistence + dynamic prompt injection | Spec files + constitution |
| **TDD** | Deep enforcement (mandatory RED-GREEN-REFACTOR) | TDD-first philosophy (enforced via agent + hooks) | Optional, template-suggested |
| **Complexity Routing** | Explicit 4-level decision tree | Implicit inference via agent auto-activation | None (one-size-fits-all) |
| **Crash Recovery** | Full state machine with step-level resumption | Session persistence via hooks | None (checkbox tracking in tasks.md) |
| **Security** | Code-level review (OWASP in Code Reviewer) | AgentShield (102 rules, 1,280 tests, prompt injection defense) | Via constitution principles |
| **Cross-Platform** | Claude Code only | Claude Code, Cursor, Codex, OpenCode | 25+ AI agents (most agent-agnostic) |
| **Continuous Learning** | Reflection agent (per-task) | Auto-pattern extraction from sessions | None |
| **Maturity** | v1.6.3 (focused, opinionated) | v1.8.0 (broad, community-driven, 50K+ stars) | 78K+ stars (GitHub-backed) |

**Core Insight**: Sparkle optimizes for *depth of process control* — every task follows a rigorous, auditable lifecycle with crash recovery and mandatory quality gates. ECC optimizes for *breadth of capability* — covering more languages, more IDEs, more domains, and more integration points, with a lighter-touch enforcement model. SK optimizes for *specification clarity* — making the spec the executable artifact that any AI agent can implement, achieving maximum agent portability at the cost of runtime sophistication.

---

## Project Overviews

### sparkle (Sparkle)

- **Positioning**: "Agentic build workflow with structured task management, TDD enforcement, and progressive context loading"
- **Version**: 1.6.3
- **Architecture**: Plugin with 11 slash commands driving a strict task lifecycle
- **Key Innovation**: Complexity-driven routing (L1-L4) with per-step state tracking enabling crash recovery from any point in the workflow
- **Design Philosophy**: Opinionated, process-heavy. Every task goes through a defined lifecycle. The system prevents shortcuts (phase gates block progression without prerequisites).
- **Strengths**: Deep TDD enforcement, exhaustive state tracking, crash resilience, user journey-driven acceptance criteria, batched parallel test execution
- **Trade-offs**: Claude Code-only, no cross-session learning automation, steeper learning curve for the full L3-L4 workflow

### everything-claude-code (ECC)

- **Positioning**: "The performance optimization system for AI agent harnesses" (Anthropic Hackathon winner)
- **Version**: 1.8.0
- **Architecture**: Plugin with 57 commands, 108 skills, 25 agents, 50+ rules, 15+ MCP servers
- **Key Innovation**: Cross-harness compatibility (Claude Code, Cursor, Codex, OpenCode) with continuous learning that auto-extracts patterns from sessions
- **Design Philosophy**: Broad, modular, community-driven. Provides a comprehensive toolkit where developers pick what they need. Less prescriptive about workflow order.
- **Strengths**: Massive skill library, cross-IDE support, AgentShield security, continuous learning, multi-language coverage (9 languages), active community (50K+ stars, 6K+ forks)
- **Trade-offs**: Less structured task lifecycle, no explicit crash recovery state machine, complexity routing is implicit rather than formalized

### GitHub spec-kit (SK)

- **Positioning**: "Spec-Driven Development — Focus on product scenarios and predictable outcomes instead of vibe coding every piece from scratch" (GitHub official project)
- **Version**: Latest (78K+ stars, 6.6K+ forks)
- **Architecture**: Agent-agnostic scaffold generating slash command templates for 25+ AI coding agents
- **Key Innovation**: Maximum agent portability — the same spec pipeline works with Claude Code, Copilot, Cursor, Gemini CLI, Codex CLI, Windsurf, and 20+ more. Specifications are the single source of truth, not the AI agent.
- **Design Philosophy**: Specification-first, waterfall-like. Every feature goes through the same 5-phase pipeline: constitution → specify → plan → tasks → implement. The spec is the "executable" artifact.
- **Strengths**: Agent-agnostic (25+ AI agents), GitHub institutional backing, constitution concept for project governance, extension system (hooks, presets, catalog), massive community adoption
- **Trade-offs**: No sub-agents or model routing, no complexity routing (one-size-fits-all pipeline), TDD is optional not enforced, no crash recovery, no persistent memory beyond spec files, criticized as "reinvented waterfall" with significant overhead (10x slower in one benchmark)

---

## Comparison by Dimension

### 3.1 Workflows & Commands

#### Sparkle: 11 Commands, Strict Lifecycle

Sparkle implements a **linear, gated workflow** where each command represents a phase in a task's lifecycle:

```
/sparkle:init → /sparkle:roadmap → /sparkle:plan → /sparkle:creative → /sparkle:build → /sparkle:reflect → /sparkle:archive
```

**Key characteristics:**
- **Phase gates**: Hard blocks prevent skipping prerequisites (e.g., can't `/sparkle:build` without a completed plan)
- **Complexity-driven routing**: Level 1 tasks skip planning/creative phases; Level 4 tasks must complete all phases including mandatory archiving
- **One phase at a time**: `/sparkle:build` completes one implementation phase, then STOPS for human review before the next phase
- **Human checkpoints**: Explicit gates between phases ensure humans stay in the loop

**Workflow by complexity:**

| Level | Path |
|-------|------|
| L1 | `/sparkle:task` → `/sparkle:build` → (optional reflect/archive) |
| L2 | `/sparkle:plan` → `/sparkle:build` → (optional reflect/archive) |
| L3 | `/sparkle:plan` → `/sparkle:creative` → `/sparkle:build` (per phase) → `/sparkle:reflect` → `/sparkle:archive` (recommended) |
| L4 | `/sparkle:plan` → `/sparkle:creative` → `/sparkle:build` (per phase) → `/sparkle:reflect` → `/sparkle:archive` (mandatory) |

#### ECC: 57 Commands, Modular Toolkit

ECC provides a **flat, modular command set** organized by domain rather than lifecycle phase:

| Category | Examples | Count |
|----------|----------|-------|
| Core Development | `/tdd`, `/plan`, `/code-review`, `/build-fix` | ~8 |
| Testing | `/e2e`, `/eval`, `/checkpoint`, `/test-coverage` | ~6 |
| Code Quality | `/refactor-clean`, `/go-review`, `/python-review` | ~10 |
| Build/Deploy | `/cpp-build`, `/go-build`, `/gradle-build` | ~8 |
| Harness Operations | `/harness-audit`, `/loop-start`, `/loop-status`, `/quality-gate` | ~6 |
| Memory/Learning | `/instinct-export`, `/evolve`, `/learn` | ~5 |
| Documentation | `/docs`, `/aside` | ~3 |
| Other | `/skill-create`, `/model-route`, etc. | ~11 |

**Key characteristics:**
- **No enforced ordering**: Commands can be invoked in any order
- **Domain-specific commands**: Language-specific build/review commands (Go, Kotlin, Python, C++, etc.)
- **Harness-level operations**: Commands for autonomous loop monitoring and harness optimization (v1.8.0)
- **Learning commands**: `/evolve` and `/learn` for continuous improvement

#### SK: 8 Commands, Linear Spec Pipeline

SK provides a **strict sequential pipeline** where specifications drive everything:

```
/speckit.constitution → /speckit.specify → /speckit.plan → /speckit.tasks → /speckit.implement
```

Optional commands: `/speckit.clarify` (structured Q&A), `/speckit.analyze` (cross-artifact consistency), `/speckit.checklist` (quality validation).

**Key characteristics:**
- **Sequential enforcement**: Each phase must complete before the next begins
- **No complexity routing**: Every feature follows the same 5-phase pipeline regardless of scope
- **Agent-agnostic**: Commands are markdown templates that any AI agent can execute
- **Spec artifacts**: Each phase produces markdown in `.specify/specs/NNN-feature-name/`
- **Constitution concept**: A governance document establishes project-wide principles before any feature work

#### Analysis

| Aspect | Sparkle | ECC | SK |
|--------|-----|-----|----|
| Lifecycle coverage | Complete (init → archive) | Partial (no explicit lifecycle) | Complete (constitution → implement) |
| Enforcement | Phase gates (hard blocks) | Agent auto-activation (soft) | Sequential ordering (soft) |
| Human checkpoints | Explicit, mandatory | Implicit via code review agent | Between each phase |
| Language breadth | Language-agnostic | 9 language-specific command sets | Language-agnostic |
| Autonomy | Controlled autonomy (one phase at a time) | Higher autonomy (loop operations) | Low (human-driven phase transitions) |
| Agent dependency | Claude Code only | Claude Code + 3 others | 25+ AI agents |

**Industry context**: The Anthropic 2026 Agentic Coding Trends Report notes that developers use AI in ~60% of work but only 0-20% is fully delegable. Sparkle's explicit human checkpoints align with this reality. ECC's autonomous loop operations (`/loop-start`) push toward higher delegation. SK takes the most conservative approach — the human writes the spec, the AI implements it, with no autonomous decision-making.

---

### 3.2 Agent Architecture

#### Sparkle: 15 Agents, Hierarchical Orchestration

Sparkle uses a **two-tier orchestration model**:

- **Tier 1 — Orchestrators**: Commands themselves (Haiku/Sonnet) coordinate the workflow
- **Tier 2 — Specialists**: Sub-agents handle specific tasks within a phase

**Agent roster:**

| Agent | Model | Role |
|-------|-------|------|
| Git Setup | Haiku | Worktree management, branch verification |
| Test Writer | Sonnet | TDD test creation (RED phase) — mandatory user journey coverage |
| Coding Agent | Sonnet → Opus | Implementation (GREEN phase) — escalates for complex refactoring |
| Test Orchestrator | Haiku | Batch coordination for parallel test execution |
| Test Runner | Haiku → Sonnet → Opus | Executes tests with model escalation on persistent failures |
| Test Fixer | Sonnet → Opus | Fixes failing tests, escalates after 3 iterations |
| Code Reviewer | Sonnet | Quality gate: security, patterns, complexity |
| Documentation | Haiku | Memory and inline doc updates |
| Architecture Design | Opus | System architecture exploration (2-4 options) |
| User Journey Design | Opus | End-to-end user flow design |
| UI/UX Design | Sonnet | Interface design exploration |
| Algorithm Design | Opus | Algorithmic approach with complexity analysis |
| Reflection | Sonnet | Dual-dimensional analysis (task quality + ecosystem effectiveness) |

**Orchestration pattern**: Pipeline with conditional branching. Each `/sparkle:build` invocation follows a fixed 11-step sequence (Git Setup → Read Context → Test Writer → Coding Agent → Test Batching → Test Execution → Integration Verification → Code Review → Documentation → Memory Update → Git Completion).

**Model escalation**: Sparkle implements a **progressive escalation** strategy:
- Start with cheapest model (Haiku for routing)
- Use Sonnet for standard coding
- Escalate to Opus only when needed (persistent test failures after 3 iterations, complex architecture, complex algorithms)

#### ECC: 25 Agents, Event-Driven Activation

ECC uses a **flat, auto-activation model**:

| Category | Agents | Models |
|----------|--------|--------|
| General Purpose | planner, architect, code-reviewer, chief-of-staff | Sonnet/Opus |
| TDD/Testing | tdd-guide, e2e-runner, build-error-resolver | Sonnet |
| Language-Specific | python-reviewer, go-reviewer, kotlin-reviewer, rust-reviewer, cpp-reviewer, java-reviewer, php-reviewer, swift-reviewer | Sonnet |
| Build Resolution | go-build-resolver, kotlin-build-resolver, java-build-resolver, cpp-build-resolver, rust-build-resolver | Sonnet |
| Specialized | database-reviewer, security-reviewer, doc-updater, refactor-cleaner | Sonnet |
| Harness Operations | loop-operator, harness-optimizer | Haiku/Sonnet |

**Orchestration pattern**: Event-driven auto-activation. Agents are triggered by context:
- Writing code → `code-reviewer` auto-activates
- Bug fix → `tdd-guide` auto-activates
- Architecture decision → `architect` auto-activates
- Security-sensitive code → `security-reviewer` auto-activates

**Model routing**: Similar Haiku/Sonnet/Opus hierarchy, but routing is per-agent rather than per-step with escalation.

#### SK: No Agents (Agent-Agnostic Scaffold)

SK deliberately does **not** spawn sub-agents or use multi-agent orchestration. It is a "workflow scaffold, not a standalone AI agent." The host agent (Claude Code, Cursor, Copilot, etc.) executes each phase as a single prompt using its own model.

**Rationale**: By not depending on any specific agent's sub-agent capabilities, SK achieves maximum portability across 25+ AI coding tools. The trade-off is that all intelligence comes from a single model per phase — no model escalation, no parallel execution, no specialized agents.

#### Analysis

| Aspect | Sparkle | ECC | SK |
|--------|-----|-----|----|
| Agent count | 15 | 25 | 0 |
| Orchestration | Fixed pipeline (11 steps) | Event-driven auto-activation | Single-model per phase |
| Model escalation | Progressive (Haiku → Sonnet → Opus per step) | Fixed per agent | None (host agent's model) |
| Language specialization | None (language-agnostic agents) | 8 language-specific reviewers + 5 build resolvers | None |
| Creative design | 4 specialized design agents (Opus) | 1 architect agent | Via spec (human-driven) |
| Parallel execution | Batched test execution (parallel) | Not explicitly parallel | None |

**Industry context**: Google's Antigravity introduced parallel multi-agent execution with 5 agents working simultaneously. AgentCoder (academic) demonstrated effectiveness of role specialization (separate programming, test design, test execution agents). Sparkle's separation of Test Writer, Coding Agent, and Test Runner aligns closely with the AgentCoder pattern. ECC's language-specific agents provide broader coverage but less deep orchestration. SK's zero-agent approach is unique — it bets that sufficiently detailed specifications can replace runtime agent sophistication.

---

### 3.3 Context Optimization

#### Sparkle: Two-Tier Progressive Loading

Sparkle implements **surgical context loading** — each build step loads only the context file needed for that specific step:

**Tier 1 — Always loaded** (by all commands):
- `complexity-evaluation.md` — Decision tree for complexity routing
- `phase-gates.md` — Hard-block prerequisites
- `model-selection-strategy.md` — Model selection rules
- `git-operations.md` — Git conventions

**Tier 2 — Step-specific** (loaded on demand):
- Planning: `level2-planning.md` through `level4-planning.md`
- Building: `step3-test-writer.md`, `step4-coding-agent.md`, ..., `step11-git-completion.md`
- Reflection: `level1-reflection.md` through `level4-reflection.md`
- Archive: `level12-archive.md`, `level3-archive.md`, `level4-archive.md`, `orphaned-files-cleanup.md`, `merge-and-pr.md`, `worktree-cleanup.md`

**Loading pattern**: After completing a step, the orchestrator loads the NEXT step's context file. Previous step context is naturally displaced from the context window. This creates a **sliding window of relevant context**.

**Additional optimization**: Agent rules are loaded selectively — only rules matching the current task's domain (identified from `agent-rules-index.md`) are passed to sub-agents.

#### ECC: Session-Based Context Management

ECC uses **session lifecycle hooks** and **context modes** for optimization:

**Context modes** (3 predefined):
- `dev.md` — Active development (write code first, prefer working solutions)
- `research.md` — Exploration and investigation
- `review.md` — Code review and verification

**Session persistence**:
- `SessionStart` hook loads previous context from `.claude/` directory
- `Stop` hook saves session summaries for continuity
- `PreCompact` hook preserves state before context compaction

**Token management strategies**:
- Strategic compact suggestions (every ~50 tool calls via hook)
- Selective MCP loading (MCPs vs CLI+skills trade-offs)
- Dynamic system prompt injection: `claude --system-prompt "$(cat memory.md)"`
- Cost tracking per session

#### SK: Artifact-Based Loading

SK loads context per-phase from spec artifacts:
- **REQUIRED**: `tasks.md`, `plan.md`
- **IF EXISTS**: `data-model.md`, `contracts/`, `research.md`, `quickstart.md`

An `update-agent-context.sh` script updates agent-specific context files (like `CLAUDE.md`) with technology information from the current plan.

**No progressive loading system**: No complexity-based context tiers, no token-aware loading, no explicit context window management. The entire spec/plan/tasks corpus is loaded at implement time.

#### Analysis

| Aspect | Sparkle | ECC | SK |
|--------|-----|-----|----|
| Loading granularity | Per-step (11+ context files for build alone) | Per-session (3 modes) | Per-phase (artifact-based) |
| Token optimization | Surgical — only current step's context in window | Strategic — compact suggestions + session summaries | None explicit |
| Context freshness | Always current step only | Session-accumulated, compacted periodically | Full spec loaded at implement time |
| Sub-agent isolation | Each agent gets only its methodology + task context | Agents get full skill + rule context | N/A (single agent) |
| Measurement | No explicit token tracking | Cost tracking per session | None |

**Industry context**: JetBrains Research (Dec 2025) found that **observation masking** — replacing old environment observations with placeholders while preserving reasoning history — reduces costs by 50%+ and outperforms LLM summarization. Sparkle's step-by-step context loading is conceptually similar: old step context is naturally displaced, while the task file preserves the reasoning history. NVIDIA's RULER benchmark shows effective context is only 50-65% of advertised window size, further validating focused context approaches. SK's approach of loading the full spec corpus risks exceeding effective context for large features.

---

### 3.4 Memory & Persistence

#### Sparkle: Structured File-Based State

Sparkle creates a **project-scoped, file-based knowledge base** that persists across all sessions:

```
.sparkle/
├── tasks/<slug>.md       # Per-task single source of truth (plan + execution state)
├── sparkle-config.md     # Plugin version, git keys, team roster
├── product.md            # Project foundation, personas, markets, NFRs
├── standards.md          # Principles, code organization, testing, test execution
├── architecture.md       # Component structure, architecture, patterns
├── technology.md         # Tech stack, external services, dev commands
├── roadmap/<feat-slug>.md            # One file per feature
├── roadmap/versions/<version-slug>.md # One file per version
├── creative/             # Design decision documents
├── reflection/           # Task quality assessments
├── archive/              # Completed task documentation
├── agent-rules/          # Custom per-project agent rules (+ _learned/)
└── agent-rules-index.md  # Generated index of the above
```

There are **no mutable registry files** — git carries that state. The task registry is
`git ls-tree <metadata_branch> .sparkle/tasks/`, the progress timeline is `git log` on the
metadata branch, and the learning timeline is `git log -- .sparkle/agent-rules/_learned/`.
Shared mutable files (`tasks.md`, `progress.md`, `roadmap.md`) were removed in v2 precisely
because every parallel feature wrote to them, producing chronic merge conflicts — see
`parallelization-redesign-v0.4.md`.

**Memory characteristics:**
- **Queryable**: Plain markdown, searchable by file/grep
- **Auditable**: Complete history in git, not in an append-only file that must be maintained
- **Structured**: Each document type has a defined schema (templates/)
- **Versioned**: sparkle-config.md tracks plugin version
- **Human-readable**: All memory is plain markdown, inspectable and editable

**Single source of truth**: Each task has ONE canonical file (`tasks/<slug>.md`) containing plan, implementation roadmap, execution state, and all tracking. Other files reference or summarize it. The slug **is** the task ID — there are no numeric task IDs.

#### ECC: Session Persistence + Dynamic Injection

ECC uses a **lighter, hook-driven memory approach**:

**Session-level persistence**:
- `SessionStart` hook loads context from `.claude/` directory
- `Stop` hook creates session summaries (what worked, what failed, next steps)
- Summaries loaded at next session start for continuity

**Dynamic memory injection**:
- `claude --system-prompt "$(cat memory.md)"` pattern for loading memory at startup
- Memory content injected into system prompt dynamically

**Continuous learning memory**:
- `Stop` hook evaluates sessions for extractable patterns
- Patterns saved to `~/.claude/skills/learned/`
- Pattern types: error resolution, user corrections, workarounds, debugging techniques, project-specific
- Patterns become reusable skills for future sessions

**No structured project knowledge base**: ECC does not create a persistent, structured project model (no equivalent of product.md, standards.md, architecture.md, etc.)

#### SK: Spec Files as Memory

SK uses **spec artifacts as persistent memory**:
- `.specify/memory/constitution.md` — Project governance principles
- `.specify/specs/NNN-feature-name/` — Per-feature spec, plan, tasks, data-model
- Tasks marked as `[X]` in `tasks.md` for progress tracking

**No structured project knowledge base** beyond the constitution and individual feature specs. No task registry, no reflection system, no archive system, no cross-feature memory.

#### Analysis

| Aspect | Sparkle | ECC | SK |
|--------|-----|-----|----|
| Persistence scope | Project-level (survives across all sessions) | Session-level + learned patterns | Per-feature (spec files) |
| Structure | Highly structured (8+ document types with schemas) | Unstructured (session summaries) | Semi-structured (spec + plan + tasks) |
| Project modeling | Deep (personas, NFRs, architecture patterns, tech stack) | None (relies on codebase inspection each time) | Constitution + per-feature specs |
| Auditability | Full (git history on the metadata branch, task archives) | Partial (session summaries) | Partial (spec files versioned in git) |
| Cross-session continuity | Full (task state preserved, resumable) | Partial (summaries + learned patterns) | Per-feature (spec files persist) |
| Self-improvement | Per-task reflection (Reflection Agent) | Auto-pattern extraction (continuous learning v2) | None |
| Semantic search | None (file/grep only) | None (file-based patterns) | None |

**Industry context**: The academic taxonomy of agent memory (arxiv:2512.13564) identifies three key functions: **factual** (what the agent knows about the world), **experiential** (what the agent has learned from actions), and **working** (active task state). Sparkle covers all three: factual (product, technology, standards), experiential (reflection, archive), working (tasks/<slug>.md execution state). ECC covers experiential (learned patterns) and partial working (session summaries) but lacks structured factual memory.

**MemGPT** (arxiv:2310.08560) introduced virtual memory management for LLMs — treating context as RAM and external storage as disk, with agents autonomously paging data in/out. Neither Sparkle nor ECC implements this, but Sparkle's progressive context loading is a manual approximation. Both projects could benefit from semantic search/retrieval (vector embeddings) over their memory stores.

---

### 3.5 TDD Enforcement

#### Sparkle: Deep, Mandatory TDD with Acceptance Criteria Tracing

Sparkle's TDD enforcement is the most rigorous aspect of the system:

**RED Phase (Step 3 — Test Writer Agent):**
- Tests written BEFORE any implementation code
- **MANDATORY**: E2E tests for ALL "MUST" acceptance criteria from user journey document
- **MANDATORY**: Tests validating architectural constraints from standards.md
- Tests categorized: unit, integration, E2E
- Coverage: happy path, edge cases, error handling, integration points
- Reports: test files created, test count, component coverage, acceptance criteria coverage

**GREEN Phase (Step 4 — Coding Agent):**
- Writes minimal code to pass all tests
- Must not exceed test requirements (Code Reviewer flags overengineering)

**Batched Execution (Steps 5-6):**
- Tests grouped by component/file into batches
- Parallel execution when batches have NO overlapping source files
- Serial execution when batches share files (conflict risk)
- Each batch: Test Orchestrator (Haiku) → Test Runner (Haiku) → captures results
- On failures: Test Fixer (Sonnet → Opus escalation after 3 iterations)

**Integration Verification (Step 7):**
- Full test suite run (catch cross-batch regressions)
- Build verification (compile/transpile)
- Lint verification
- All three MUST pass before proceeding

**Quality Gate (Step 8 — Code Reviewer):**
- Security review (XSS, SQL injection, command injection)
- Dependency security audit
- Pattern compliance review
- Provides feedback for refinement loop

**Acceptance Criteria Tracing**: The chain from user story → user journey definition → acceptance criteria → test cases → implementation creates full traceability. Every "MUST" in the user journey must have a corresponding test.

#### ECC: TDD-First Philosophy with Hook Enforcement

ECC enforces TDD through a combination of agent behavior and hooks:

**TDD Cycle**: `/tdd` command activates the `tdd-guide` agent which enforces RED → GREEN → REFACTOR.

**Hook-based enforcement**:
- `PostToolUse` hooks check for console.log statements (anti-pattern warnings)
- TypeScript type checking after edits
- Auto-formatting (Prettier/Biome)
- Quality gate checks after tool completion

**Testing infrastructure**:
- `/e2e` command for E2E test generation and running
- `/test-coverage` for coverage tracking
- `/checkpoint` for verification points
- Build error resolvers for 5 languages

**Coverage requirement**: 80%+ minimum (enforced in rules, not structurally)

#### SK: Optional, Template-Suggested TDD

SK's approach to testing is **opt-in**:
- The tasks template states: "Tests are OPTIONAL — only include them if explicitly requested in the feature specification"
- The implement command says "Follow TDD approach" but only if test tasks exist in the task list
- The constitution template has a placeholder for "Test-First (NON-NEGOTIABLE)" but this is a suggestion
- No dedicated test-writing agents, test runners, or test-fixing loops

**Criticism**: A Scott Logic review found that SK's spec overhead (10x slower) did not produce meaningfully better code quality — bugs were found through functional testing, not specification clarity.

#### Analysis

| Aspect | Sparkle | ECC | SK |
|--------|-----|-----|----|
| Enforcement model | Structural (phases can't proceed without tests) | Behavioral (agent + hooks encourage TDD) | Optional (template-suggested) |
| Acceptance criteria tracing | Full (journey → AC → tests → code) | None (tests are independent) | Specs define what to test, but no enforcement |
| Batched parallel execution | Yes (non-overlapping batches run in parallel) | No explicit batching | None |
| Model escalation on failures | Yes (Haiku → Sonnet → Opus) | No explicit escalation | None |
| Integration verification | Mandatory (full suite + build + lint) | Via hooks (type check, format) | None |
| Coverage tracking | Per-component, per-AC reporting | 80% minimum threshold | None |

**Industry context**: TDFlow (CMU/UCSD/JHU) achieved **88.8% on SWE-Bench Lite** and **94.3% on SWE-Bench Verified** using a 4-agent TDD decomposition: test generation → patch proposing → debugging → revision. Sparkle's architecture (Test Writer → Coding Agent → Test Runner → Test Fixer) directly parallels this pattern. The Tweag Agentic Coding Handbook recommends "tests as natural language specs" and "one behavior per prompt cycle" — Sparkle's acceptance criteria tracing implements the former. SK's optional testing stands in contrast to the industry trend toward mandatory TDD in agentic workflows.

---

### 3.6 Complexity Routing

#### Sparkle: Explicit 4-Level Decision Tree

Sparkle uses a **formalized decision tree** in `complexity-evaluation.md`:

```
Q1: Bug fix, typo, simple config? → Level 1
Q2: Single file (1-3 files), obvious solution? → Level 1
Q3: Simple enhancement, no design decisions? → Level 2
Q4: Design needed, multiple components? → Level 3
Q5: System-wide impact, phased implementation? → Level 4
```

**Routing effects:**

| Level | Files | Components | Design | Phases | Creative | Mandatory Steps |
|-------|-------|------------|--------|--------|----------|-----------------|
| 1 | 1-3 | 1 | None | 1 | No | task → build |
| 2 | 3-10 | 1-3 | None | 1-2 | Optional | plan → build |
| 3 | 10-30 | 3-10 | 1-3 | 2-5 | Required | plan → creative → build → reflect |
| 4 | 30+ | 10+ | 3+ | 5+ | Required (multi) | plan → creative → build → reflect → archive |

**Each level loads different context**: Level-specific planning rules, implementation rules, reflection rules, and archive rules. A Level 1 task never sees Level 4 planning context.

#### ECC: Implicit Inference via Agent Auto-Activation

ECC does not use explicit complexity levels. Instead, complexity is **inferred** through:

- Agent auto-activation rules (complex features → planner auto-activates)
- Model routing based on task characteristics
- `/model-route` command for explicit routing override
- Harness-level monitoring (`/harness-audit`) for workload optimization

**Implied routing**: The system adapts by activating more agents for complex tasks and fewer for simple ones, but this is emergent behavior rather than a defined classification.

#### SK: No Complexity Routing

SK has **no complexity evaluation or routing**. Every feature — from a one-line typo fix to a multi-component architectural change — goes through the same 5-phase pipeline (constitution → specify → plan → tasks → implement).

This is a deliberate design choice: SK prioritizes simplicity and agent-agnosticism over workflow optimization. The overhead for small tasks is significant.

#### Analysis

Sparkle's explicit routing is more **predictable and auditable** — you always know what workflow a task will follow. ECC's implicit routing is more **flexible and adaptive** — it can handle tasks that don't fit neatly into 4 categories. SK's one-size-fits-all approach is the simplest but imposes unnecessary overhead on small tasks. The trade-off is between process discipline (Sparkle), organic adaptation (ECC), and universality (SK).

**Industry context**: AI model routers are becoming standard. NVIDIA's LLM-Router and hybrid AI routers demonstrate the value of dynamic routing. IDC projects 70% of top AI enterprises will use dynamic model routing by 2028. Sparkle's explicit classification is more formalized than most tools in the ecosystem. SK's lack of routing may become a bottleneck as it scales to diverse task types.

---

### 3.7 Interruption Recovery

#### Sparkle: Full State Machine with Step-Level Resumption

Sparkle's crash recovery is a **first-class architectural feature**:

**Execution State** (in `tasks/<slug>.md`):
```markdown
## Execution State
**Build Status**: RUNNING
**Current Phase**: Phase 2 - API Integration
**Current Step**: Step 6 - Test Execution
**Status**: RUNNING
**Started**: 2026-03-18T10:30:00Z

### Sub-Agent: Test Runner Batch 2
**Status**: RUNNING
**Agent ID**: abc123
**Started**: 2026-03-18T10:32:00Z

### Completed Steps
- Step 0.5 Git Setup: COMPLETE (10:25:00Z)
- Step 3 Test Writer: COMPLETE (10:27:00Z) - 45 tests created
- Step 4 Coding Agent: COMPLETE (10:29:00Z)
- Step 5 Test Batching: COMPLETE (10:30:00Z) - 3 batches
```

**Resumption logic** (in `/sparkle:build`, `/sparkle:reflect`, `/sparkle:creative`):
1. Check Build Status = RUNNING
2. Check Can Resume = YES
3. Identify last completed step
4. Check sub-agent IDs and statuses (via TaskOutput)
5. Skip completed steps, resume from first incomplete step
6. Log "RESUMING INTERRUPTED [PHASE]"

**Safety guarantees:**
- Sub-agent outputs (created files) persist even if the orchestrator crashes
- Task file Execution State provides complete context for resumption
- Progress.md provides historical narrative
- Archive safety gate (Step 5.0) checks for uncommitted work before any destructive operation

#### ECC: Session Persistence via Hooks

ECC handles interruptions through **session lifecycle hooks**:

- `SessionStart` loads previous session context
- `Stop` hook saves session summary (what worked, failed, next steps)
- `PreCompact` preserves state before compaction

**Limitations**: No step-level tracking, no sub-agent state persistence, no automatic resumption logic. Recovery relies on the session summary providing enough context for a human to resume manually.

#### SK: No Crash Recovery

SK has no crash recovery mechanism. The `/speckit.implement` command marks tasks as `[X]` in `tasks.md` as they complete, providing basic progress tracking. But there is no automatic resumption — a human must manually identify where implementation stopped and re-invoke the command.

#### Analysis

| Aspect | Sparkle | ECC | SK |
|--------|-----|-----|----|
| Granularity | Step-level (11 steps tracked) | Session-level | Task-level (checkbox) |
| Automatic resumption | Yes (detects interrupted state, resumes) | No (manual resume from summary) | No |
| Sub-agent state | Tracked (agent IDs, statuses) | Not tracked | N/A |
| Work preservation | Guaranteed (files persist, safety gates) | Best-effort (session summaries) | Spec files persist |
| Multi-task support | Yes (each task has independent state) | N/A (no task concept) | Per-feature task list |

Sparkle's crash recovery is significantly more sophisticated and represents a genuine architectural advantage for long-running, multi-phase tasks.

---

### 3.8 Security

#### Sparkle: Code-Level Security in Review Pipeline

Sparkle embeds security into the build workflow:

- **Code Reviewer agent**: Checks for XSS, SQL injection, command injection, and other OWASP Top 10 vulnerabilities
- **Dependency audit**: Flags significant package upgrades and vulnerable versions
- **standards.md**: Can encode security-related architectural constraints (e.g., "all user input must be sanitized through X")
- **Test Writer**: Creates security-focused tests when standards.md contains security patterns

**Scope**: Code-level security only. No agent-level security (prompt injection defense, sandboxing).

#### ECC: Multi-Layer Security with AgentShield

ECC has a **comprehensive security posture**:

**AgentShield** (`ecc-agentshield` npm package):
- 102 security rules
- 1,280 tests
- 23 anomaly types detected
- OWASP Top 10 coverage

**InsAIts integration** (opt-in MCP server):
- AI security monitoring
- Transitive prompt injection defense
- Anomaly detection for agent behavior
- Python MCP server

**Security Guide** (28 KB):
- Attack vector documentation
- Sandboxing strategies
- Prompt injection defense
- Agent-level security patterns

**Hook-based enforcement**:
- `PreToolUse` hooks can block dangerous operations
- Dev server blocker (tmux enforcement)
- Doc file warning for non-standard files

#### SK: Constitution-Based Security

SK addresses security through the **constitution** — a governance document that can include security principles (e.g., "no hardcoded secrets", "input validation required"). These are advisory, not enforced at runtime.

#### Analysis

| Aspect | Sparkle | ECC | SK |
|--------|-----|-----|----|
| Code security | In Code Reviewer (OWASP checks) | In security-reviewer agent + rules | Via constitution principles |
| Agent security | None | AgentShield (102 rules, 1,280 tests) | None |
| Prompt injection | Not addressed | InsAIts + documentation | Not addressed |
| Sandboxing | Not addressed | Documented strategies | Not addressed |
| Dependency audit | In Code Reviewer | In security rules | None |

ECC's security coverage is substantially broader, addressing not just code security but also agent-level threats (prompt injection, anomalous behavior). SK relies entirely on the constitution to communicate security expectations.

---

### 3.9 Cross-Platform Support

#### Sparkle: Claude Code Only

Sparkle is designed exclusively for Claude Code as a plugin. No IDE integration, no cross-harness support.

#### ECC: 4 Platforms

ECC supports:
- **Claude Code** (primary) — Full plugin with all features
- **Cursor IDE** (`.cursor/` directory) — Rules and skills adapted for Cursor
- **Codex** (`.codex/` directory) — Tool mapping for Codex CLI
- **OpenCode** (`.opencode/` directory) — OpenCode IDE integration

**Cross-harness abstraction**: Skills use Claude Code tool names, with platform-specific mappings for other harnesses (e.g., `references/codex-tools.md`).

#### SK: 25+ AI Agents (Maximum Portability)

SK achieves the broadest platform support of all three projects:
- Claude Code, GitHub Copilot, Cursor, Gemini CLI, Codex CLI, Windsurf, Kilo Code, Amp, Qoder, and 15+ more
- `specify init --ai <agent>` generates agent-specific command files in the correct directory format
- Works with any agent that supports slash commands or markdown prompt templates

#### Analysis

| Aspect | Sparkle | ECC | SK |
|--------|-----|-----|----|
| Platforms | 1 (Claude Code) | 4 (CC, Cursor, Codex, OpenCode) | 25+ AI agents |
| Integration depth | Deep (plugin API, sub-agents, Task API) | Medium (per-platform adapters) | Shallow (markdown templates) |
| Portability | None | Moderate | Maximum |

SK wins on portability but at the cost of depth — it cannot leverage agent-specific features like sub-agents or model routing. ECC provides a middle ground. Sparkle's Claude Code exclusivity limits adoption but allows the deepest integration.

---

### 3.10 Documentation & Onboarding

#### Sparkle: Technical, Focused

- **CLAUDE.md** (main reference) — Plugin structure, commands, complexity levels, sub-agents, memory structure
- **README.md** — Installation, overview, quick start
- **Templates** (6 files) — Starter templates for memory documents
- **Context files** — Serve as both documentation and runtime instructions

**Onboarding path**: Install → `/sparkle:init` → follow complexity-based workflow

#### ECC: Comprehensive, Multi-Language

- **4 Major Guides**: Shorthand (15 KB), Longform (16 KB), Security (28 KB), OpenClaw (43 KB)
- **README variants**: English (56 KB), Chinese simplified, Chinese traditional, Japanese, Korean
- **CONTRIBUTING.md** (10 KB) — Contribution guidelines
- **AGENTS.md** (7 KB) — Agent specifications
- **TROUBLESHOOTING.md** (9 KB) — Common issues
- **Examples directory** — Project templates

#### SK: GitHub-Quality Documentation

- **Official documentation site**: github.github.io/spec-kit/
- **README**: Comprehensive with quick start, philosophy, agent support matrix
- **Blog posts**: GitHub Blog announcement, Microsoft Developer Blog deep-dive
- **Community reviews**: Scott Logic, Medium comparisons, vibecoding.app review

#### Analysis

| Aspect | Sparkle | ECC | SK |
|--------|-----|-----|----|
| Documentation volume | ~20 KB | ~160 KB+ | Extensive (official docs site) |
| Languages | English only | 5 languages | English |
| Guides | 1 (CLAUDE.md) | 4 specialized guides | Official docs + blog posts |
| Contribution docs | None | CONTRIBUTING.md | GitHub standard |
| Troubleshooting | None | TROUBLESHOOTING.md | In docs |
| Examples | Templates | Project templates | CLI scaffolding |

ECC has the most comprehensive in-repo documentation. SK benefits from GitHub institutional backing with external documentation and blog coverage.

---

### 3.11 Extensibility

#### Sparkle: Agent Rules + Templates

**Extension points:**
- **Agent rules** (`.sparkle/agent-rules/`): Custom per-project rules that agents load
- **Templates**: Modify memory document templates
- **standards.md**: Encode project-specific architectural constraints
- **Hooks**: Session logging (hooks.json)

**Adding new capabilities requires modifying the plugin source** (adding commands, agents, or context files).

#### ECC: Skills + Hooks + MCPs + Rules

**Extension points:**
- **108 Skills**: Domain knowledge modules (can add new ones via `/skill-create`)
- **Hooks**: 15+ event-driven automations with runtime gating (`ECC_HOOK_PROFILE`, `ECC_DISABLED_HOOKS`)
- **15+ MCP servers**: Pluggable external tool integrations
- **50+ Rules**: Language-specific and common guidelines
- **Continuous learning**: Auto-generates new skills from session patterns

**`/skill-create`**: Generates new skills from git history — a meta-extensibility feature.

#### SK: Extensions + Presets + Hooks

SK has a **formal extension system**:
- **Extensions**: RFC-based with hooks (`before_implement`, `after_implement`), a catalog system, and community extensions
- **Presets**: Customize the entire SDD experience (templates, naming, terminology)
- **Constitution**: Project-wide governance that shapes all subsequent phases
- `/skill-create` equivalent: None, but extensions can add new behaviors

#### Analysis

| Aspect | Sparkle | ECC | SK |
|--------|-----|-----|----|
| User-addable modules | Agent rules (simple) | Skills, hooks, rules, MCPs (rich) | Extensions, presets |
| Auto-generation | None | `/skill-create` from git history, continuous learning | None |
| Hook customization | Basic (session logging) | Rich (15+ hooks, runtime profiles, enable/disable) | Extension hooks (before/after implement) |
| External integrations | None | 15+ MCP servers | None |
| Plugin modification needed | For new commands/agents | Rarely (modular design) | Rarely (extension system) |

ECC is the most extensible. SK's extension system is more formal (RFC-based) but less feature-rich. Sparkle requires plugin source modification for new capabilities.

---

### 3.12 Continuous Learning

#### Sparkle: Per-Task Reflection

Sparkle's learning mechanism is the **Reflection Agent** (`/sparkle:reflect`):

**Dual-dimensional analysis:**
1. **Task Implementation Quality**: Requirements achievement, code quality, testing thoroughness, technical decisions, performance
2. **Claude Code Ecosystem Effectiveness**: Command workflow gaps, context file usefulness, sub-agent performance, tool effectiveness, memory organization, progressive context loading efficiency

**Metrics extraction**: Analyzes agent logs by task (`.agent-logs/claude/by-task/<slug>/`), counts tool usage, sub-agent invocations, error recovery events, build sessions, test iterations.

**Output**: `.sparkle/reflection/<slug>-reflection.md` — a comprehensive assessment stored in Memory.

**Limitation**: Reflections are stored but not automatically fed back into future behavior. A human must read reflections and update standards.md or agent rules to close the feedback loop.

#### ECC: Automated Pattern Extraction

ECC's learning mechanism is **Continuous Learning v2**:

**Automatic extraction** (via `Stop` hook):
- Evaluates each session for extractable patterns
- Pattern types: error resolution, user corrections, workarounds, debugging techniques, project-specific
- Patterns saved to `~/.claude/skills/learned/`
- Configurable extraction thresholds and auto-approval

**Feedback loop**: Extracted patterns become **reusable skills** automatically loaded in future sessions. No human intervention required.

**Commands**: `/evolve`, `/learn`, `/instinct-export`, `/instinct-import` for manual learning management.

#### SK: No Continuous Learning

SK has no learning or reflection mechanism. Each feature spec is independent — there is no system for extracting patterns from completed features or improving the process over time. The constitution serves as static governance but does not evolve automatically.

#### Analysis

| Aspect | Sparkle | ECC | SK |
|--------|-----|-----|----|
| Trigger | Manual (`/sparkle:reflect`) | Automatic (every session end) | None |
| Analysis depth | Deep (dual-dimensional, metrics extraction) | Shallow (pattern matching) | None |
| Feedback loop | Open (human must act on reflections) | Closed (patterns auto-applied) | None |
| Scope | Per-task | Per-session | None |
| Actionability | High (detailed recommendations) | Medium (reusable patterns) | None |

Sparkle provides deeper analysis; ECC provides automated feedback loops. SK has no learning mechanism. The ideal would combine Sparkle's deep reflection with ECC's automatic pattern application.

---

## Industry Context

### How Each Aligns with Current Research

| Research Finding | Sparkle Alignment | ECC Alignment | SK Alignment |
|-----------------|---------------|---------------|--------------|
| **TDFlow** (4-agent TDD, 94.3% SWE-Bench Verified) | Strong — same agent decomposition (Test Writer, Coder, Runner, Fixer) | Moderate — TDD enforced but not as structurally decomposed | Weak — TDD optional |
| **Observation Masking** (JetBrains, 50%+ cost reduction) | Strong — step-by-step context loading displaces old observations | Weak — relies on periodic compaction | Weak — full spec loaded |
| **MemGPT** (virtual memory management) | Partial — file-based memory is a manual approximation | Weak — session summaries only | Weak — spec files only |
| **Agent Memory Taxonomy** (factual/experiential/working) | Full coverage (product/standards/architecture=factual, reflection=experiential, task state=working) | Partial (learned patterns=experiential, session state=working) | Partial (constitution=factual, specs=working) |
| **AgentCoder** (role specialization) | Strong — 15 specialized agents with clear roles | Moderate — 25 agents but less tightly orchestrated | None — single-agent |
| **SWE-bench patterns** (test-driven, iterative) | Strong — mandatory TDD, iterative test fixing with escalation | Moderate — TDD encouraged, build error resolvers available | Weak — spec-driven, not test-driven |

### Comparison to Other Tools

| Tool | Similarity to Sparkle | Similarity to ECC | Similarity to SK |
|------|-------------------|-------------------|------------------|
| **Devin** (Cognition) | Both use multi-phase task execution | Both aim for autonomous coding | Both separate planning from implementation |
| **OpenHands** | Sparkle's event-sourced task state resembles OpenHands' event sourcing | ECC's auto-activation resembles OpenHands' agent coordination | Less similar |
| **Kiro** (AWS) | Kiro's spec-driven development (EARS notation) parallels Sparkle's user journey definitions | Less similar | Most similar — both are spec-driven with sequential phases |
| **Aider** | Both are CLI-focused | Both integrate with git workflows | Less similar (Aider is iterative, SK is waterfall) |
| **Cursor Rules** | Sparkle's standards.md serves a similar role | ECC's 50+ rules files are a direct analog | SK's constitution serves a similar role |
| **Superpowers** (Claude Code plugin) | Both enforce structured workflows with lifecycle skills | Less similar — Superpowers is closer to Sparkle | Less similar |
| **Taskmaster AI** | Both have task registries and lifecycle tracking | Less similar | Both break features into dependency-aware task lists |

### Gaps and Opportunities

**Sparkle gaps:**
- No cross-platform support (Claude Code only)
- No agent-level security (prompt injection defense)
- No automated feedback loop (reflections require human action)
- No semantic search over memory
- No language-specific optimizations
- No continuous learning automation
- Limited documentation for onboarding

**ECC gaps:**
- No structured project knowledge base (rediscovers project context each session)
- No crash recovery state machine
- No explicit complexity routing
- No acceptance criteria tracing (tests → user journey)
- No mandatory phase gates
- No batched parallel test execution
- No formal task lifecycle management

**SK gaps:**
- No sub-agents or model routing (single-agent execution)
- No TDD enforcement (tests are optional)
- No complexity routing (one-size-fits-all pipeline)
- No crash recovery state machine
- No continuous learning or reflection
- No agent-level security
- No context optimization or token management
- Criticized as "reinvented waterfall" with 10x overhead in benchmarks
- No batched or parallel execution

**Shared gaps (all three projects):**
- No vector/semantic search over memory
- No formal benchmarking against SWE-bench or similar
- No multi-repository coordination
- No real-time collaboration features

---

## Key Findings Summary

### Architecture Philosophy
- **Sparkle** = depth-first: fewer commands, deeply orchestrated, strict lifecycle, crash-resilient
- **ECC** = breadth-first: more commands, more agents, more languages, more platforms, lighter enforcement
- **SK** = spec-first: specification clarity over runtime sophistication, maximum agent portability

### Strongest Advantages

**Sparkle excels at:**
- **Crash recovery**: Full state machine with step-level resumption — unique in the ecosystem
- **TDD rigor**: Mandatory test-first with acceptance criteria tracing from user journey to test cases
- **Process discipline**: Phase gates prevent shortcuts; complexity routing ensures appropriate workflow
- **Project memory**: Structured knowledge base (8+ document types) provides deep project understanding across sessions
- **Context efficiency**: Per-step progressive loading is well-aligned with JetBrains' observation masking research

**ECC excels at:**
- **Breadth of coverage**: 57 commands, 108 skills, 9 languages, 4 platforms
- **Security**: AgentShield (102 rules, 1,280 tests) + prompt injection defense
- **Extensibility**: Skills, hooks, rules, MCPs — all user-extensible without plugin modification
- **Continuous learning**: Automated pattern extraction creates a closed feedback loop
- **Community**: 50K+ stars, 6K+ forks, 30+ contributors, multi-language docs
- **Cross-platform**: Works across Claude Code, Cursor, Codex, and OpenCode

**SK excels at:**
- **Agent portability**: Works with 25+ AI coding agents — most portable of all three
- **Specification clarity**: Detailed specs eliminate ambiguity before implementation begins
- **Constitution governance**: Project-wide principles established before any feature work
- **Simplicity**: No agent-specific features to learn; markdown templates are universally understood
- **Institutional backing**: GitHub-maintained with 78K+ stars and official documentation
- **Extension ecosystem**: RFC-based extensions, presets, and community catalog

### Key Trade-offs

| Decision | Sparkle Choice | ECC Choice | SK Choice | Industry Trend |
|----------|-----------|-----------|-----------|----------------|
| Process vs. flexibility | Strict process | Flexible toolkit | Strict spec pipeline | Moving toward structured (Kiro, TDFlow) |
| Depth vs. breadth | Deep in workflow | Broad in capability | Deep in specification | Both needed; depth for quality, breadth for adoption |
| Explicit vs. implicit routing | Explicit (L1-L4) | Implicit (auto-activation) | None (uniform) | Explicit routing growing (NVIDIA LLM-Router) |
| Manual vs. auto learning | Manual (reflection) | Automatic (pattern extraction) | None | Automatic preferred (continuous learning) |
| Single vs. multi-platform | Single (Claude Code) | Multi (4 platforms) | Universal (25+ agents) | Multi-platform is table stakes |
| Agent sophistication vs. portability | Maximum sophistication | High sophistication | Maximum portability | Sophistication wins on quality; portability wins on adoption |

### Ideal Synthesis

A best-of-all system would combine:
1. Sparkle's **crash recovery state machine** with ECC's **session persistence hooks**
2. Sparkle's **structured memory** with ECC's **continuous learning automation**
3. Sparkle's **TDD enforcement with AC tracing** with ECC's **language-specific agents**
4. Sparkle's **explicit complexity routing** with ECC's **agent auto-activation** (use explicit routing for the main workflow, auto-activation for auxiliary tasks)
5. Sparkle's **progressive context loading** with ECC's **strategic compaction hooks**
6. ECC's **AgentShield security** applied to Sparkle's **agent pipeline**
7. SK's **agent portability** with Sparkle's **deep orchestration** (generate agent-specific adapters from a common workflow definition)
8. SK's **constitution concept** merged with Sparkle's **standards.md** (project governance + architectural constraints in one place)
9. SK's **specification clarity** feeding into Sparkle's **user journey definitions** (spec → journey → AC → tests → code)
10. **Semantic search** (from MemGPT/Mem0 research) over all projects' memory stores

---

## Sources

### Primary Sources (Codebase Exploration)
- sparkle v1.6.3 — full codebase analysis (11 commands, 15 agents, 30+ context files, 6 templates)
- everything-claude-code v1.8.0 — full codebase analysis (57 commands, 25 agents, 108 skills, 50+ rules, 15+ MCPs)
- GitHub spec-kit — web research + repository analysis (8 commands, 0 agents, spec-driven pipeline)

### Academic Papers
- **TDFlow**: Test-Driven Development for AI Agents (CMU/UCSD/JHU) — arxiv:2510.23761
- **MemGPT**: Towards LLMs as Operating Systems — arxiv:2310.08560
- **Memory in the Age of AI Agents**: Taxonomy — arxiv:2512.13564
- **OpenHands SDK**: Composable Agent Platform — arxiv:2511.03690
- **AFlow**: Automating Agentic Workflow Generation (ICLR 2025 Oral)
- **AgentCoder**: Multi-Agent Code Generation with Role Specialization

### Industry Reports & Research
- Anthropic 2026 Agentic Coding Trends Report
- JetBrains Research: Efficient Context Management for Coding Agents (Dec 2025)
- NVIDIA RULER: Context Window Benchmark
- IDC: Dynamic Model Routing Projections (2028)

### Tool Documentation
- Tweag Agentic Coding Handbook (TDD patterns)
- Kiro.dev (spec-driven development, EARS notation)
- Google Antigravity (parallel multi-agent execution)
- Cognition Devin (annual performance review 2025)
- SWE-bench Leaderboards (swebench.com)
- ComposioHQ/awesome-claude-plugins (ecosystem catalog)
- GitHub spec-kit repository (github.com/github/spec-kit)
- GitHub Blog: Spec-Driven Development with AI (2025-09-02)
- Microsoft Developer Blog: Diving Into Spec-Driven Development
- Scott Logic: Putting Spec Kit Through Its Paces — Radical Idea or Reinvented Waterfall?
- Medium: Agentic Coding — GSD vs Spec Kit vs OpenSpec vs Taskmaster AI

### Community
- Simon Willison: Agentic Engineering Patterns
- Letta: Agent Memory Architecture
- Faros AI: Best AI Coding Agents 2026
- Composio: Top Claude Code Plugins