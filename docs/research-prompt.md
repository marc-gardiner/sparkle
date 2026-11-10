# Agentic Coding Plugin Research Prompt

Use this prompt to do a deep comparative analysis of your Claude Code plugin against other agentic coding projects. Run this in plan mode (`/plan`) for best results.

---

## The Main Prompt

```
/plan I want you to do deep research and compare, in depth, this project against
the leading agentic coding workflow projects. Specifically compare against:

1. **everything-claude-code** (https://github.com/affaan-m/everything-claude-code, now named ECC; the old URL redirects) -
   the community-driven Claude Code skills/rules ecosystem
2. **GitHub spec-kit** (https://github.com/github/spec-kit) -
   GitHub's specification-driven approach to AI-assisted development
3. **agent-skills** (https://github.com/addyosmani/agent-skills) -
   Production-grade engineering skills for AI coding agents - from Google engineers
4. **Any other notable projects** you find during web research (e.g., SWE-agent,
   OpenHands, Aider, Cursor rules ecosystems, etc.)

For each project (including ours), analyze and compare how they address:

- **Workflows & Commands** - What lifecycle do tasks follow? What commands exist?
- **Agent Architecture** - Subagents, model selection, orchestration patterns
- **Context Optimization** - How are context windows managed? Progressive loading?
- **Memory & Persistence** - How does project knowledge persist across sessions?
- **TDD Enforcement** - How is testing discipline maintained?
- **Proof that a check ran** - When a step says it checked something (tests, standards, security), is that shown by a script's exit code or a record, or only by the model saying so?
- **Work Sizing** - How is a request sized, split, and matched to the right amount of process?
- **Interruption Recovery** - How are crashes/timeouts handled?
- **Security** - Code review, prompt injection defense, secrets handling
- **Cross-Platform Support** - Which IDEs/tools are supported?
- **Continuous Learning** - How do agents improve over time from experience?
- **Extensibility** - How easy is it to customize for different teams/projects?
- **Documentation & Onboarding** - How do new users get started?

Search the web for blog posts, papers, and announcements about each project.
Compare against academic research on agentic software engineering where relevant.

Produce a thorough markdown report that includes:
1. An executive summary comparison table
2. Deep analysis of each dimension with specific examples
3. Key findings and recommended improvements for our project
4. Sources

Save the report to docs/comparison-report.md
```

## Follow-Up Prompts

After the initial report, these follow-up prompts drive actionable improvements:

### Get prioritized improvements
```
Give me the top 5 improvements we could make to this project to improve agentic
development outcomes (adoption, developer experience, quality of results, etc.)
```

### Design a specific improvement
```
Plan the best way to address [IMPROVEMENT NAME] in this project. Consider:
- What changes to the plugin itself vs project-level memory files
- This is a plugin used by many teams on different projects that all need autonomy
- Optimize for the best outcomes while keeping the system intuitive to use
- Changes should be as concise as possible, use progressive disclosure, and
  consolidate where possible to limit sprawl
```

### Brainstorm architecture for a new capability
```
Would it be better to have a dedicated agent for [CAPABILITY] that the [WORKFLOW]
calls, rather than adding it as a standalone step? Brainstorm how we could best
achieve the outcomes while optimizing the intuitive use of this tooling.
```
