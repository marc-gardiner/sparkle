# Brainstorming Engine

The conversational engine for `/sparkle:brainstorm`. Turns an idea into an approved
design through natural, one-question-at-a-time dialogue, then hands the approved
design to the command's artifact-production step. Adapted from the superpowers
brainstorming skill for the Sparkle.

## Conversation Principles

- **One question at a time.** Never batch questions. If a topic needs more
  exploration, break it into multiple turns.
- **Multiple choice preferred** over open-ended when it fits.
- **YAGNI ruthlessly** — strip unnecessary features from every design.
- **Explore alternatives** — always propose 2–3 approaches before settling.
- **Incremental validation** — present the design in sections, get approval on
  each before moving on.
- **Be flexible** — go back and re-clarify when something stops making sense.
- **No complexity talk.** Never ask the user to pick a level or mention L1–L4.
  Scope is discovered through the conversation, not selected.
- **Ground every question and approach in loaded memory-bank knowledge**
  (personas, Guiding Principles, tech stack, learned rules, existing roadmap).
  This is what makes the dialogue informed rather than generic.

## Flow

1. **Assess scope.** If the idea spans multiple independent subsystems, say so
   first and help decompose into sub-projects; brainstorm the first one. Do not
   refine details of something that needs decomposition.
2. **Clarifying questions**, one at a time — purpose, constraints, success
   criteria. Prefer multiple choice. Reference what the memory bank already
   knows.
3. **Propose 2–3 approaches** with trade-offs; lead with a recommendation and
   say why, grounded in standards.md/architecture.md/technology.md.
4. **Present the design section by section** — architecture, components, data
   flow, error handling, testing — scaling each section to its complexity. Ask
   after each section whether it looks right.
5. **Design for isolation and clarity** — units with one clear purpose,
   well-defined interfaces, independently testable.

## HARD GATE

Do NOT create a branch, write any memory-bank file, or commit anything until the
user has explicitly approved the full design. This applies to every idea
regardless of perceived simplicity. The design may be short, but it must be
presented and approved first. When approved, return control to the command's
artifact-production step.