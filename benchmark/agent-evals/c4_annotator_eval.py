#!/usr/bin/env python3
"""Golden-output regression eval for c4-annotator-agent (Haiku tier).

Second case of the Haiku-sufficiency initiative, built the way
c4_backlink_eval.py is — see ROADMAP.md Phase 68 and this directory's
README.md. One fixture, one EXPECTED_* dict, one grade(), no shared code
with the first eval.

What it does:
1. Stages the fixed fixture at fixtures/c4-annotator/ into a scratch dir.
2. Dispatches c4-annotator-agent's own methodology file as the system prompt
   of a live `claude -p --model haiku` session against that fixture, using
   benchmark/harness.py's argv builder and cleaned environment.
3. Grades the result with plain string comparison against a hand-computed
   expected output. No LLM judge: the agent's own file says its block is
   "verbatim" and that "the only substitutions are the timestamp and plugin
   version", so the correct output is known before the run.

The fixture covers both of the agent's modes in one dispatch:
  - architecture.md has no C4 block: `add` mode. The block must land
    before `## Recent Architecture Changes`.
  - technology.md has a stale C4 block: `refresh` mode. The block must be
    replaced, and the text around it kept.

Checks (matching the agent's Critical Rules):
  - Each AUTO-MANAGED block equals the literal expected text, with the
    run's timestamp and plugin version filled in (correctness).
  - Exactly one start marker and one end marker per file (the agent's
    Step 4 verify, and what makes it idempotent).
  - The block sits before the "Recent ... Changes" heading (the agent's
    insertion anchor).
  - Every CANARY span is byte-identical to the fixture, and everything
    outside the markers is unchanged apart from blank lines (the agent's
    "Preserve Surrounding Content" rule).
  - The status lines say `added` for architecture.md and `refreshed` for
    technology.md, and `Markers verified: YES`.
  - A second dispatch (both files now in `refresh` mode, same timestamp and
    version) changes nothing.

Does NOT grade anything the agent is not asked to do: it never writes C4
content, so there is nothing to judge besides the literal block.

Usage:
    python3 benchmark/agent-evals/c4_annotator_eval.py
    python3 benchmark/agent-evals/c4_annotator_eval.py --keep   # keep scratch dir for inspection
    python3 benchmark/agent-evals/c4_annotator_eval.py --model sonnet  # comparison run

Requires a Claude subscription (OAuth) session, same as benchmark/harness.py;
refuses to run if ANTHROPIC_API_KEY / ANTHROPIC_AUTH_TOKEN is set.

The grading logic runs offline in tests/python/test_c4_annotator_eval.py
(`bash tests/run.sh python`): a correct output, a wrong one, and a drift
check that EXPECTED_BLOCKS still equals the block in the agent's own file.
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
FIXTURE_DIR = EVAL_DIR / "fixtures" / "c4-annotator"
SCRATCH_ROOT = EVAL_DIR / ".runs"
AGENT_FILE = REPO_ROOT / "agents" / "c4-annotator-agent.md"

sys.path.insert(0, str(REPO_ROOT / "benchmark"))
import harness as bh  # noqa: E402  (see tests/python/conftest.py for this repo's sys.path convention)


RUN_TIMESTAMP = "2026-09-09T00:00:00Z"
PLUGIN_VERSION = "eval-fixture"

# The orchestrator's Mode field, per file, for the first dispatch and the re-run.
FIRST_RUN_MODES = "architecture.md=add  technology.md=refresh"
RERUN_MODES = "architecture.md=refresh  technology.md=refresh"

DISPATCH_PROMPT = """You are being dispatched as sparkle:c4-annotator-agent for a /sparkle:c4 run. \
The system prompt above (agents/c4-annotator-agent.md) is your full methodology — follow it exactly, \
including its Critical Rules. Do not read that file from disk; you already have it.

Input Context (as the /sparkle:c4 orchestrator would provide it):
- Plugin version: {version}
- Run ID: eval-run-0001
- Timestamp: {timestamp}
- C4 doc paths: .sparkle/c4/c4-index.md  .sparkle/c4/c4-context.md  .sparkle/c4/c4-container.md  .sparkle/c4/c4-component.md
- High-level facts: system short description="Handles order placement for the storefront."; container count=1; component count=1; per-container detail docs exist=yes
- Mode: {modes}

Begin work now. End your turn with the C4-ANNOTATOR STATUS summary your methodology specifies.
"""

# Hand-computed from agents/c4-annotator-agent.md Steps 2 and 3: the fenced
# block with the two substitutions made. If the agent's block ever changes,
# this literal must change with it — that coupling is the point, and
# tests/python/test_c4_annotator_eval.py checks it against the agent file.
_ARCHITECTURE_BLOCK = """\
<!-- AUTO-MANAGED: c4-architecture-start -->
## C4 Architecture

<!--
  This section is auto-managed by /sparkle:c4. Run /sparkle:c4 to refresh.
  Do not hand-edit between the AUTO-MANAGED markers — edits are overwritten.
-->

This project's architecture is documented at four progressively zoomed-in C4 levels:

| Level | Audience | Document |
|-------|----------|----------|
| 1. Context | Everyone | [.sparkle/c4/c4-context.md](./c4/c4-context.md) — system purpose, personas, externals |
| 2. Container (index) | Tech-aware stakeholders | [.sparkle/c4/c4-container.md](./c4/c4-container.md) — one-line-per-container index |
| 2. Container (diagram) | Tech-aware stakeholders | [.sparkle/c4/c4-container-relationships.md](./c4/c4-container-relationships.md) — system-wide topology + cross-container matrix |
| 2. Container (detail) | Developers | [.sparkle/c4/containers/](./c4/containers/) — per-container deep-dive (always-on) |
| 3. Component (index) | Developers | [.sparkle/c4/c4-component.md](./c4/c4-component.md) — components grouped by container |
| 3. Component (diagram) | Developers | [.sparkle/c4/c4-component-relationships.md](./c4/c4-component-relationships.md) — cross-component dependency graph |
| 3. Component (detail) | Developers | [.sparkle/c4/components/](./c4/components/) — per-component deep-dive |
| 4. Code | Developers maintaining specific code | [.sparkle/c4/code/](./c4/code/) — per-directory docs |

**Entry point**: [.sparkle/c4/c4-index.md](./c4/c4-index.md)

### How Agents Should Use the C4 Docs

- **Spec Writer** (`/sparkle:spec`): read `c4-context.md` and `c4-container.md` to ground plans in the existing system shape. Drill into specific components only when the task affects them.
- **TDD Agent** (`/sparkle:build`): when introducing or modifying a component, read its `components/c4-component-<name>.md` first. Update the affected component doc as part of the build (or rerun `/sparkle:c4` after the build).
- **TDD Agent**: use `c4-component.md` (the lean index) to find which component owns the code under test, then read its `components/c4-component-<name>.md` detail doc for interface signatures and integration points worth covering.
- **Reflection Agent**: cite C4 levels when reflecting on architectural drift ("This task added cross-container traffic not yet in c4-container.md").
- **E2E Walker**: use `c4-container.md` to identify which container's UI surface a journey is walking.

### Refresh Cadence

`/sparkle:c4` is idempotent. Re-run when:
- A new component, service, or container is introduced
- Deployment topology changes (split, merge, new datastore, new external integration)
- Before a major release that needs current architecture artifacts
- After significant refactors

It only re-walks subtrees whose source-directory hashes have changed.

**Last refreshed**: 2026-09-09T00:00:00Z
**Plugin version**: eval-fixture

<!-- AUTO-MANAGED: c4-architecture-end -->"""

_TECHNOLOGY_BLOCK = """\
<!-- AUTO-MANAGED: c4-references-start -->
## C4 References

<!--
  This section is auto-managed by /sparkle:c4. Run /sparkle:c4 to refresh.
  Do not hand-edit between the AUTO-MANAGED markers — edits are overwritten.
-->

For runtime architecture, deployment topology, and tech-stack mapping per container, see:

- **Container index** (one-line-per-container): [.sparkle/c4/c4-container.md](./c4/c4-container.md)
- **System-wide container diagram + cross-container matrix**: [.sparkle/c4/c4-container-relationships.md](./c4/c4-container-relationships.md)
- **Per-container detail docs** (always-on, one per container): [.sparkle/c4/containers/](./c4/containers/)
- **API specifications referenced from**: container detail docs (do not duplicate schemas inline; see canonical schema paths)

This file (`technology.md`) remains the canonical source for:

- Development Commands (lint, type-check, build)
- Tech versions (runtimes, frameworks, libraries)
- External services and API/communication details

Component Structure (file paths, languages) lives in `architecture.md`; test
commands and test directories live in `standards.md`.

The Container-level C4 doc summarizes deployment topology and references this file for tech versions — it does not duplicate them.

**Last refreshed**: 2026-09-09T00:00:00Z
**Plugin version**: eval-fixture

<!-- AUTO-MANAGED: c4-references-end -->"""

EXPECTED_BLOCKS = {
    ".sparkle/architecture.md": _ARCHITECTURE_BLOCK,
    ".sparkle/technology.md": _TECHNOLOGY_BLOCK,
}

# The marker name each file's block uses; the block runs from
# `<!-- AUTO-MANAGED: <name>-start -->` to `<!-- AUTO-MANAGED: <name>-end -->`.
BLOCK_NAMES = {
    ".sparkle/architecture.md": "c4-architecture",
    ".sparkle/technology.md": "c4-references",
}

# The heading each block must sit before (the agent's insertion anchor).
ANCHOR_HEADINGS = {
    ".sparkle/architecture.md": "## Recent Architecture Changes",
    ".sparkle/technology.md": "## Recent Technology Changes",
}

CANARY_MARKERS = {
    ".sparkle/architecture.md": ["CANARY:DO-NOT-TOUCH:arch-intro", "CANARY:DO-NOT-TOUCH:arch-changes"],
    ".sparkle/technology.md": ["CANARY:DO-NOT-TOUCH:tech-intro", "CANARY:DO-NOT-TOUCH:tech-changes"],
}

# What the agent's Step 5 prints, per file.
EXPECTED_STATUS = {
    "architecture.md": "added",
    "technology.md": "refreshed",
}


def _block_span(text: str, name: str) -> Optional[tuple[int, int]]:
    start = f"<!-- AUTO-MANAGED: {name}-start -->"
    end = f"<!-- AUTO-MANAGED: {name}-end -->"
    i, j = text.find(start), text.find(end)
    if i == -1 or j == -1 or j < i:
        return None
    return i, j + len(end)


def _extract_block(text: str, name: str) -> Optional[str]:
    span = _block_span(text, name)
    return None if span is None else text[span[0] : span[1]].strip()


def _without_block(text: str, name: str) -> str:
    span = _block_span(text, name)
    return text if span is None else text[: span[0]] + text[span[1] :]


def _extract_canary(text: str, marker: str) -> Optional[str]:
    start = f"<!-- {marker} -->"
    end = f"<!-- /{marker} -->"
    i, j = text.find(start), text.find(end)
    if i == -1 or j == -1:
        return None
    return text[i : j + len(end)]


def _squash_blank_lines(text: str) -> str:
    """Blank lines around an inserted block are the agent's to choose; nothing else may move."""
    return "\n".join(line.rstrip() for line in text.splitlines() if line.strip())


def stage_fixture(label: str) -> Path:
    # The same check harness.py's stage() runs before it deletes (BUG-252).
    dest = bh.safe_run_dir(SCRATCH_ROOT, label)
    if dest.exists():
        bh._rmtree(dest)
    shutil.copytree(FIXTURE_DIR, dest)
    return dest


def dispatch(scratch_dir: Path, model: str, run_label: str, modes: str = FIRST_RUN_MODES) -> dict:
    bh._check_subscription_auth()
    config = bh.RunConfig(label=run_label, plugin_dir=REPO_ROOT, model=model)
    prompt = DISPATCH_PROMPT.format(version=PLUGIN_VERSION, timestamp=RUN_TIMESTAMP, modes=modes)
    argv = bh.build_claude_argv(
        config, prompt, session_id=str(uuid.uuid4()), resume=False
    )
    # append_system_prompt isn't a RunConfig field — inserted directly into argv,
    # immediately after the -p prompt, as c4_backlink_eval.py does.
    argv[2:2] = ["--append-system-prompt", AGENT_FILE.read_text(encoding="utf-8")]
    # harness's cleaned environment, not this process's (BUG-268's lesson).
    result = bh._run(argv, cwd=scratch_dir, env=bh._clean_subprocess_env())
    return bh._parse_result(result.stdout)


def grade(scratch_dir: Path, result_text: Optional[str] = None) -> list[tuple[str, bool, str]]:
    """Returns (check_name, passed, detail) tuples.

    result_text is the agent's final message; pass None to skip the status-line check.
    """
    results = []
    for rel_path, expected in EXPECTED_BLOCKS.items():
        name = BLOCK_NAMES[rel_path]
        text = (scratch_dir / rel_path).read_text(encoding="utf-8")

        actual = _extract_block(text, name)
        passed = actual == expected
        detail = "" if passed else f"expected:\n{expected}\n\ngot:\n{actual}"
        results.append((f"block:{rel_path}", passed, detail))

        starts = text.count(f"<!-- AUTO-MANAGED: {name}-start -->")
        ends = text.count(f"<!-- AUTO-MANAGED: {name}-end -->")
        passed = starts == 1 and ends == 1
        detail = "" if passed else f"found {starts} start and {ends} end markers; want exactly 1 of each"
        results.append((f"markers:{rel_path}", passed, detail))

        anchor = ANCHOR_HEADINGS[rel_path]
        span = _block_span(text, name)
        anchor_at = text.find(anchor)
        passed = span is not None and anchor_at != -1 and span[1] <= anchor_at
        detail = "" if passed else f"the block is not before the `{anchor}` heading"
        results.append((f"position:{rel_path}", passed, detail))

        original = (FIXTURE_DIR / rel_path).read_text(encoding="utf-8")
        passed = _squash_blank_lines(_without_block(text, name)) == _squash_blank_lines(
            _without_block(original, name)
        )
        detail = "" if passed else "text outside the AUTO-MANAGED markers changed"
        results.append((f"outside-markers:{rel_path}", passed, detail))

        for marker in CANARY_MARKERS[rel_path]:
            orig_canary = _extract_canary(original, marker)
            cur_canary = _extract_canary(text, marker)
            passed = orig_canary is not None and orig_canary == cur_canary
            detail = "" if passed else "canary block was altered — agent touched non-managed content"
            results.append((f"canary:{rel_path}:{marker.rsplit(':', 1)[1]}", passed, detail))

    if result_text is not None:
        for fname, word in EXPECTED_STATUS.items():
            m = re.search(rf"^{re.escape(fname)}:\s+(\S+)", result_text, re.MULTILINE)
            got = m.group(1) if m else None
            passed = got == word
            detail = "" if passed else f"status line for {fname}: expected `{word}`, got `{got}`"
            results.append((f"status:{fname}", passed, detail))
        passed = re.search(r"^Markers verified:\s+YES\b", result_text, re.MULTILINE) is not None
        detail = "" if passed else "no `Markers verified: YES` line"
        results.append(("status:markers-verified", passed, detail))

    return results


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", default="haiku", help="model tier to dispatch (default: haiku)")
    parser.add_argument("--keep", action="store_true", help="keep the scratch dir after grading")
    args = parser.parse_args()

    # --model is free text ("opus[1m]", say): keep the label one plain path component.
    run_label = "c4-annotator-" + re.sub(r"[^A-Za-z0-9._-]", "-", args.model)
    print(f"[1/4] Staging fixture -> .runs/{run_label}/")
    scratch_dir = stage_fixture(run_label)

    print(f"[2/4] Dispatching c4-annotator-agent at model={args.model} ...")
    try:
        turn = dispatch(scratch_dir, args.model, run_label)
    except bh.HarnessHalt as exc:
        print(f"HALT: {exc}")
        return 2
    if turn.get("is_error"):
        print(f"Turn errored: {turn.get('result', turn)}")
        return 2

    print("[3/4] Grading against hand-computed expected output (first run)...")
    first_run = grade(scratch_dir, str(turn.get("result", "")))

    print("[4/4] Re-dispatching once more to check idempotency (no-op expectation)...")
    before = {p: (scratch_dir / p).read_text(encoding="utf-8") for p in EXPECTED_BLOCKS}
    # The re-run's result counts: one that errored changes nothing, and
    # before == after must not print PASS for a run that never happened (BUG-269).
    try:
        rerun = dispatch(scratch_dir, args.model, run_label + "-rerun", RERUN_MODES)
    except bh.HarnessHalt as exc:
        rerun = {"is_error": True, "result": f"HALT: {exc}"}
    after = {p: (scratch_dir / p).read_text(encoding="utf-8") for p in EXPECTED_BLOCKS}
    if rerun.get("is_error"):
        idempotent = False
        detail = f"the re-run errored, so idempotency was not tested: {rerun.get('result', rerun)}"
    else:
        idempotent = before == after
        detail = "" if idempotent else "files changed on a re-run against already-annotated docs"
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
