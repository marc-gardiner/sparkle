# Output-Token Discipline (latency convention)

Decode is **serial** and per output token is ~20–400× slower than prefill, so a turn's
wall-clock ≈ `TTFT + (time-per-token × output_tokens)`. Cutting output ~50% cuts a
turn's latency ~50% (Anthropic/OpenAI latency guidance). This is distinct from the
token-COST work (caching, observation masking trim *input*); this trims the *decode*
that dominates each turn. It compounds with reasoning-`effort` (lever 1, the mechanical
half) and turn-reduction (fewer turns × shorter turns).

## The split (a quality guard)

Token usage explains ~80% of quality variance, and aggressive output cuts hold quality
on **easy/scoped/mechanical** work but can shallow out **hard reasoning**. So prune
**per-stage**, never globally:

- **Prune freely on mechanical, structured output:** execution-state tracking, completion
  checklists and reports, documentation, status lines. These map to the Haiku agents
  (documentation, verifier) and the build session's bookkeeping. Haiku agents take an `effort`
  like the others (`medium` in their frontmatter, per `context/model-selection-strategy.md`); the
  prompt is a further lever on top of it.
- **Keep the explanation where the output is the reasoning:** TDD implementation decisions,
  review judgment, architecture, algorithm and journey design. These are the `effort: high` and
  `medium` agents. Drop their preamble, but keep the "why" of each decision.

## Techniques (apply to the mechanical side)

1. **Emit deltas, not full re-prints.** The biggest Sparkle win: the build session updates
   execution state with a one-line delta (`verifier → PASS · 14 affected tests`),
   not a re-print of the whole task file section every step. Write a full block (the
   phase's `## Trust Ledger` entry) only at phase boundaries.
2. **Compress checklists/reports** to a one-line status + only the fields that vary.
3. **Suppress preamble/postamble** — no "Here's what I'll do…", no "In summary…".
4. **Don't restate context** — never re-echo the task, re-quote a file just read, or
   repeat a provided block (SYSTEM PATTERNS, NAMING). Reference it; don't reprint it.
5. **Prefer structured/terse returns** — a fixed JSON/structured block (the verifier
   already does this) decodes far fewer tokens than prose narration.

## Where it applies in Sparkle

- **Build-session state tracking** (`commands/build.md § Rules`, the little-narration rule) — delta
  updates per step; full block only at phase boundary. (See the note there.)
- **Phase Completion / Final checklists** — compress to status + varying fields.
- **Agent completion signals** — one-line per iteration; keep every report as terse.

## Composition

`effort` (lever 1) mechanically caps output incl. thinking; this convention is the
prompt-content half. Together: mechanical stages run low effort + terse output; reasoning
stages keep their thinking but still drop preamble and context-restatement.