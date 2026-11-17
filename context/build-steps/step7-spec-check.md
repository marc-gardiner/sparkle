### Step 7.4: Spec Validation (opt-in — projects with a Story Complete universe)

A project that set `universe_path` in `.sparkle/sparkle-config.md`
keeps its specification as a Story Complete universe, and this step runs Story Complete's
validator over it. **The verifier runs it; you decide.** It runs, on the config you
materialized (`step7-integration-verification.md` § Steps 7.4, 7.4b, 7.4d and 7.4e):

```bash
bash ${CLAUDE_PLUGIN_ROOT}/scripts/spec-gate.sh --config "$CFG" [WORKTREE_PATH]
```

`scripts/spec-gate.sh` owns every decision about the result — whether the key is set,
whether `nsm-validate` is installed, whether the universe holds any nodes, and what
each `nsm-validate` exit code means — so nothing here re-derives it. Its last line is
the `spec:` line; its exit code is the result:

| `spec:` | Exit | Meaning | Gate |
|---|---|---|---|
| `n/a` | 0 | No `universe_path` — the project has not opted in | Proceed, exactly as before this step existed |
| `PASS` | 0 | `nsm-validate` exit 0. `PASS with warnings` when its `Overall` was `WARN` | Proceed |
| `FAIL` | 1 | `nsm-validate` exit 1 — **the spec has a problem** | ESCALATE: fix the universe |
| `ERROR` | 2 | **Run wrong, or nothing to validate** — not installed, universe missing or holding no nodes, `nsm-validate` exit 2, or a crash | ESCALATE: fix the setup |

**No fix loop, either way.** A spec FAIL is not something the phase's code caused and
not something a TDD agent may edit its way past: the universe is the human's statement of
what must be true, and an agent rewriting it until the validator goes green is the exact
failure this gate exists to stop. An ERROR is a setup problem the TDD agent cannot fix.
Both escalate at once, with the gate's output, and neither spends the loop's budget.

**Why FAIL and ERROR stay separate.** They send the human to different places. FAIL
means read `nsm-validate`'s `[BLOCK]` lines and correct the spec; ERROR means install the
validator, fix `universe_path`, or author the missing nodes. The script prints which,
and the install command when that is the cause.

**What a PASS does not mean.** `nsm-validate` checks that the universe is present and
internally valid — schema, references, graph, universe assertions. It does **not** check
that this phase's tests exercise the universe's scenes; that is Test Continuity, which Sparkle does not check yet. Known validator gaps are listed in the trust package's `### Not covered`
(`${CLAUDE_PLUGIN_ROOT}/context/close/trust-package.md`).
