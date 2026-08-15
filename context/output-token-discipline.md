# Output-Token Discipline (latency convention)

Decode is **serial** and per output token is ~20–400× slower than prefill, so a turn's
wall-clock ≈ `TTFT + (time-per-token × output_tokens)`. Cutting output ~50% cuts a
turn's latency ~50% (Anthropic/OpenAI latency guidance). This is distinct from the
token-COST work (caching, observation masking trim *input*); this trims the *decode*
that dominates each turn. It compounds with reasoning-`effort` (lever 1, the mechanical
half) and turn-reduction (fewer turns × shorter turns).

## The split (NON-NEGOTIABLE quality guard)

Token usage explains ~80% of quality variance, and aggressive output cuts hold quality
on **easy/scoped/mechanical** work but can shallow out **hard reasoning**. So prune
**per-stage**, never globally:

- **PRUNE freely on mechanical/structured output:** execution-state tracking, completion
  checklists/reports, documentation, git-setup JSON, status lines. These map to the
  Haiku agents (git-setup, documentation) and orchestrator bookkeeping. Haiku takes no
  `effort`, so for those the prompt is the only lever.
- **PRESERVE verbosity where the output IS the reasoning:** TDD implementation decisions,
  code-review judgment, architecture/algorithm/journey design. These are the
  `effort: high`/`medium` agents — do NOT make their reasoning terse.

## Techniques (apply to the mechanical side)

1. **Emit deltas, not full re-prints.** The biggest Sparkle win: the orchestrator updates
   execution state with a one-line delta (`Step 6 → COMPLETE · 2 batches · 14 tests`),
   not a re-print of the whole `## Workflow Provenance` block every step. Write the full
   block only at phase boundaries / for crash-recovery checkpoints.
2. **Compress checklists/reports** to a one-line status + only the fields that vary.
3. **Suppress preamble/postamble** — no "Here's what I'll do…", no "In summary…".
4. **Don't restate context** — never re-echo the task, re-quote a file just read, or
   repeat a provided block (SYSTEM PATTERNS, NAMING). Reference it; don't reprint it.
5. **Prefer structured/terse returns** — a fixed JSON/structured block (git-setup already
   does this) decodes far fewer tokens than prose narration.

## Where it applies in Sparkle

- **Orchestrator execution-state tracking** (`commands/build.md` State Tracking) — delta
  updates per step; full block only at phase boundary. (See the note there.)
- **Phase Completion / Final checklists** — compress to status + varying fields.
- **Agent completion signals** — one-line per iteration (the batch agent already does this
  for its fix loop via observation masking; extend the same terseness to all reports).

## Composition

`effort` (lever 1) mechanically caps output incl. thinking; this convention is the
prompt-content half. Together: mechanical stages run low effort + terse output; reasoning
stages keep their thinking but still drop preamble and context-restatement.