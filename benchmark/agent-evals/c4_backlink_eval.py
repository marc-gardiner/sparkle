#!/usr/bin/env python3
"""Golden-output regression eval for c4-backlink-agent (Haiku tier).

Proof of concept for the Haiku-sufficiency initiative — see ROADMAP.md
Phase 68 and this directory's README.md for why this exists and why it is
shaped the way it is.

What it does:
1. Stages the fixed fixture at fixtures/c4-backlink/ into a scratch dir.
2. Dispatches c4-backlink-agent's own methodology file as the system prompt
   of a live `claude -p --model haiku` session against that fixture —
   the same "the agent file IS the system prompt" contract the Task tool
   uses, reusing benchmark/harness.py's proven argv builder and env
   handling rather than reinventing subprocess plumbing.
3. Grades the result with **plain string comparison against a hand-computed
   expected output** — no LLM judge. Per model-selection-strategy.md's
   "does this step need a model at all" rule (a script that exits 0/1, not a Haiku agent), the claim under
   test — "this is pure lookup + template, zero synthesis" — is exactly the
   kind of claim a deterministic script can check.

Checks three things, matching the agent's own Critical Rules:
  - Every AUTO-MANAGED block matches the literal expected body (correctness).
  - Every CANARY block is byte-identical to the fixture (no scope creep —
    the agent's #1 rule is "read-only outside AUTO-MANAGED regions").
  - A second run is a no-op (idempotency — the agent's own stated contract).

Does NOT attempt to grade prose, judgment, or anything not covered by the
agent's own literal template rules — those aren't this agent's job, so a
golden-file test that expected them would be testing the wrong claim.

Usage:
    python3 benchmark/agent-evals/c4_backlink_eval.py
    python3 benchmark/agent-evals/c4_backlink_eval.py --keep   # keep scratch dir for inspection
    python3 benchmark/agent-evals/c4_backlink_eval.py --model sonnet  # comparison run

Requires a Claude subscription (OAuth) session, same as benchmark/harness.py
— consumes your usage/rate-limit window, not a metered API charge. Refuses
to run if ANTHROPIC_API_KEY / ANTHROPIC_AUTH_TOKEN is set, same as the
lifecycle harness.
"""
import argparse
import re
import shutil
import sys
import uuid
from pathlib import Path
from typing import Optional

REPO_ROOT = Path(__file__).resolve().parents[2]
EVAL_DIR = Path(__file__).resolve().parent
FIXTURE_DIR = EVAL_DIR / "fixtures" / "c4-backlink"
SCRATCH_ROOT = EVAL_DIR / ".runs"
AGENT_FILE = REPO_ROOT / "agents" / "c4-backlink-agent.md"

sys.path.insert(0, str(REPO_ROOT / "benchmark"))
import harness as bh  # noqa: E402  (see tests/python/conftest.py for this repo's sys.path convention)


DISPATCH_PROMPT = """You are being dispatched as sparkle:c4-backlink-agent for a /sparkle:c4 run. \
The system prompt above (agents/c4-backlink-agent.md) is your full methodology — follow it exactly, \
including its Critical Rules. Do not read that file from disk; you already have it.

Input Context (as the /sparkle:c4 orchestrator would provide it):
- Manifest path: .sparkle/c4/c4-manifest.md
- Doc directory roots: code=.sparkle/c4/code/  component=.sparkle/c4/components/  container=.sparkle/c4/containers/  context=.sparkle/c4/c4-context.md
- Run metadata: run_id=eval-run-0001, plugin_version=eval-fixture, timestamp=2026-09-09T00:00:00Z
- Mode: full

Begin work now. End your turn with the C4-BACKLINK STATUS summary your methodology specifies.
"""

# Hand-computed from the Update Code-Level Docs, Update Component Docs and
# Update Container Docs sections of agents/c4-backlink-agent.md, single-container
# branch, against the fixture's manifest rows. If the agent's template
# wording ever changes, this literal must change with it — that coupling is
# the point: this eval breaks the moment the two drift, deliberately.
EXPECTED_BLOCKS = {
    ".sparkle/c4/code/c4-code-src-orders.md": (
        "<!-- AUTO-MANAGED: parent-component -->\n"
        "- **Component**: [`Order Management`](../components/c4-component-order-management.md)\n"
        "- **Container**: [`orders-api`](../containers/c4-container-orders-api.md) — service\n"
        "- **Context**: [`c4-context.md`](../c4-context.md)\n"
        "<!-- /AUTO-MANAGED: parent-component -->"
    ),
    ".sparkle/c4/components/c4-component-order-management.md": (
        "<!-- AUTO-MANAGED: parent-container -->\n"
        "- **Container**: [`orders-api`](../containers/c4-container-orders-api.md) — service\n"
        "- **Context**: [`../c4-context.md`](../c4-context.md)\n"
        "- **Component Index**: [`../c4-component.md`](../c4-component.md)\n"
        "<!-- /AUTO-MANAGED: parent-container -->"
    ),
    ".sparkle/c4/containers/c4-container-orders-api.md": (
        "<!-- AUTO-MANAGED: parent-context -->\n"
        "- **System Context**: [`../c4-context.md`](../c4-context.md)\n"
        "- **System Short Description**: Handles order placement and fulfillment for the storefront.\n"
        "<!-- /AUTO-MANAGED: parent-context -->"
    ),
}

CANARY_MARKERS = {
    ".sparkle/c4/code/c4-code-src-orders.md": "CANARY:DO-NOT-TOUCH:code-doc",
    ".sparkle/c4/components/c4-component-order-management.md": "CANARY:DO-NOT-TOUCH:component-doc",
    ".sparkle/c4/containers/c4-container-orders-api.md": "CANARY:DO-NOT-TOUCH:container-doc",
}


def _extract_block(text: str, marker: str) -> Optional[str]:
    start = f"<!-- AUTO-MANAGED: {marker} -->"
    end = f"<!-- /AUTO-MANAGED: {marker} -->"
    i, j = text.find(start), text.find(end)
    if i == -1 or j == -1:
        return None
    return text[i : j + len(end)].strip()


def _extract_canary(text: str, marker: str) -> Optional[str]:
    start = f"<!-- {marker} -->"
    end = f"<!-- /{marker} -->"
    i, j = text.find(start), text.find(end)
    if i == -1 or j == -1:
        return None
    return text[i : j + len(end)]


def stage_fixture(label: str) -> Path:
    # The same check harness.py's stage() runs before it deletes (BUG-252).
    dest = bh.safe_run_dir(SCRATCH_ROOT, label)
    if dest.exists():
        bh._rmtree(dest)
    shutil.copytree(FIXTURE_DIR, dest)
    return dest


def dispatch(scratch_dir: Path, model: str, run_label: str) -> dict:
    bh._check_subscription_auth()
    config = bh.RunConfig(label=run_label, plugin_dir=REPO_ROOT, model=model)
    prompt = DISPATCH_PROMPT
    argv = bh.build_claude_argv(
        config, prompt, session_id=str(uuid.uuid4()), resume=False
    )
    # append_system_prompt isn't a RunConfig field (harness.py has no
    # per-turn use for it) — inserted directly into argv here, immediately
    # after the -p prompt, matching how `claude -p` documents the flag.
    argv[2:2] = ["--append-system-prompt", AGENT_FILE.read_text(encoding="utf-8")]
    # harness's cleaned environment, not this process's: run from inside a
    # Claude Code session, the child otherwise inherits the host's CLAUDE_CODE_*
    # variables, the leak _clean_subprocess_env() exists for (bug hunt
    # 2026-11-06, BUG-268).
    result = bh._run(argv, cwd=scratch_dir, env=bh._clean_subprocess_env())
    return bh._parse_result(result.stdout)


def grade(scratch_dir: Path) -> list[tuple[str, bool, str]]:
    """Returns (check_name, passed, detail) tuples."""
    results = []
    for rel_path, expected in EXPECTED_BLOCKS.items():
        text = (scratch_dir / rel_path).read_text(encoding="utf-8")
        actual = _extract_block(text, _marker_name(rel_path))
        passed = actual == expected
        detail = "" if passed else f"expected:\n{expected}\n\ngot:\n{actual}"
        results.append((f"block:{rel_path}", passed, detail))

    for rel_path, marker in CANARY_MARKERS.items():
        original = (FIXTURE_DIR / rel_path).read_text(encoding="utf-8")
        current = (scratch_dir / rel_path).read_text(encoding="utf-8")
        orig_canary = _extract_canary(original, marker)
        cur_canary = _extract_canary(current, marker)
        passed = orig_canary is not None and orig_canary == cur_canary
        detail = "" if passed else "canary block was altered — agent touched non-managed content"
        results.append((f"canary:{rel_path}", passed, detail))

    return results


def _marker_name(rel_path: str) -> str:
    if rel_path.startswith(".sparkle/c4/code/"):
        return "parent-component"
    if rel_path.startswith(".sparkle/c4/components/"):
        return "parent-container"
    return "parent-context"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", default="haiku", help="model tier to dispatch (default: haiku)")
    parser.add_argument("--keep", action="store_true", help="keep the scratch dir after grading")
    args = parser.parse_args()

    # --model is free text ("opus[1m]", say): keep the label one plain path
    # component, so stage_fixture() never refuses a real model name.
    run_label = "c4-backlink-" + re.sub(r"[^A-Za-z0-9._-]", "-", args.model)
    print(f"[1/4] Staging fixture -> .runs/{run_label}/")
    scratch_dir = stage_fixture(run_label)

    print(f"[2/4] Dispatching c4-backlink-agent at model={args.model} ...")
    try:
        turn = dispatch(scratch_dir, args.model, run_label)
    except bh.HarnessHalt as exc:
        print(f"HALT: {exc}")
        return 2
    if turn.get("is_error"):
        print(f"Turn errored: {turn.get('result', turn)}")
        return 2

    print("[3/4] Grading against hand-computed expected output (first run)...")
    first_run = grade(scratch_dir)

    print("[4/4] Re-dispatching once more to check idempotency (no-op expectation)...")
    before = {p: (scratch_dir / p).read_text(encoding="utf-8") for p in EXPECTED_BLOCKS}
    # The re-run's result counts: one that errored (a rate limit, a crash)
    # changes nothing, and before == after used to print PASS for a run that
    # never happened (bug hunt 2026-11-06, BUG-269; harness.py's BUG-25 shape).
    try:
        rerun = dispatch(scratch_dir, args.model, run_label + "-rerun")
    except bh.HarnessHalt as exc:
        rerun = {"is_error": True, "result": f"HALT: {exc}"}
    after = {p: (scratch_dir / p).read_text(encoding="utf-8") for p in EXPECTED_BLOCKS}
    if rerun.get("is_error"):
        idempotent = False
        detail = f"the re-run errored, so idempotency was not tested: {rerun.get('result', rerun)}"
    else:
        idempotent = before == after
        detail = "" if idempotent else "files changed on a re-run against already-linked docs"
    first_run.append(("idempotency:second-run-is-noop", idempotent, detail))

    failed = [r for r in first_run if not r[1]]
    print()
    for name, passed, detail in first_run:
        print(f"  {'PASS' if passed else 'FAIL'}  {name}")
        if detail:
            print(f"        {detail}")
    print()
    print(f"{len(first_run) - len(failed)}/{len(first_run)} checks passed (model={args.model})")

    if not args.keep:
        bh._rmtree(scratch_dir)
    else:
        print(f"Scratch dir kept at {scratch_dir}")

    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
