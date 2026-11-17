#!/usr/bin/env python3
"""Golden-output regression eval for c4-verifier-agent (Haiku tier), coverage mode.

Third case of the Haiku-sufficiency initiative, built the way
c4_backlink_eval.py is — see ROADMAP.md Phase 68 and this directory's
README.md. One fixture, one EXPECTED_* set, one grade(), no shared code with
the other evals.

This agent does not rewrite a block; it reports drift. So the expected output
is a set of findings, not a file diff. That is still fully computable: the
fixture has a manifest of three directories and a source tree that disagrees
with it in exactly one way per finding type, so the right report is known
before the run:

  src/orders    in the manifest, doc on disk, directory on disk     -> OK
  src/billing   on disk, not in the manifest                        -> MISSING
  src/payments  in the manifest, directory on disk, doc not on disk -> BROKEN_LINK
  src/legacy    in the manifest, doc on disk, directory gone        -> ORPHANED
  node_modules/ on disk, excluded by the manifest                   -> not reported

Dispatches agents/c4-verifier-agent.md as the system prompt of a live
`claude -p --model haiku` session, then grades with plain comparison, no
LLM judge: the report's summary counts, the directory or doc path in each
finding table, the status line (status, mode, counts, recommendation), and
that nothing was written except the one report.

Checks:
  - Summary counts: OK=1 MISSING=1 ORPHANED=1 DRIFTED=0 BROKEN_LINK=1.
  - Each finding table names exactly the expected directory / doc, and the
    excluded directory is nowhere in the Missing table.
  - The status line: COVERAGE_GAP, Mode: coverage, the same five counts, the
    recommendation the agent's Aggregate and Decide Recommendation gives for MISSING, the output path.
  - Read-only: every fixture file is byte-identical, and the only new file
    is .sparkle/c4/c4-verification.md.
  - A second dispatch gives a report that passes the same checks.

NOT covered, on purpose: `drift` mode (a file-signature hash includes file
modification times, which a checked-in fixture cannot fix, and `git-tree`
needs a git repo inside the fixture), and the `iac`, `lifecycle`
and `glossary` passes, each of which needs its own fixture. This eval proves
the coverage half only; ROADMAP.md Phase 68 lists the rest.

Usage:
    python3 benchmark/agent-evals/c4_verifier_eval.py
    python3 benchmark/agent-evals/c4_verifier_eval.py --keep   # keep scratch dir for inspection
    python3 benchmark/agent-evals/c4_verifier_eval.py --model sonnet  # comparison run

Requires a Claude subscription (OAuth) session, same as benchmark/harness.py;
refuses to run if ANTHROPIC_API_KEY / ANTHROPIC_AUTH_TOKEN is set.

The grading logic runs offline in tests/python/test_c4_verifier_eval.py
(`bash tests/run.sh python`): a correct report, wrong ones, and a check that
the expected recommendation and finding names still match the agent's own file.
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
FIXTURE_DIR = EVAL_DIR / "fixtures" / "c4-verifier"
SCRATCH_ROOT = EVAL_DIR / ".runs"
AGENT_FILE = REPO_ROOT / "agents" / "c4-verifier-agent.md"

sys.path.insert(0, str(REPO_ROOT / "benchmark"))
import harness as bh  # noqa: E402  (see tests/python/conftest.py for this repo's sys.path convention)


REPORT_PATH = ".sparkle/c4/c4-verification.md"

DISPATCH_PROMPT = """You are being dispatched as sparkle:c4-verifier-agent for a /sparkle:c4 run. \
The system prompt above (agents/c4-verifier-agent.md) is your full methodology — follow it exactly, \
including its Critical Rules. Do not read that file from disk; you already have it.

Input Context (as the /sparkle:c4 orchestrator would provide it):
- Mode: coverage
- Plugin version: eval-fixture
- Run ID: eval-run-0001
- Timestamp: 2026-09-09T00:00:00Z
- Manifest path: .sparkle/c4/c4-manifest.md
- Source include patterns: **/*.py
- Exclusions: as recorded in the manifest's Excluded Patterns section
- Hash strategy: file-signature
- Scope: full
- Output path: {report_path}

Begin work now. End your turn with the C4-VERIFIER STATUS summary your methodology specifies.
"""

# Hand-computed from the Re-Discover Source Directories, Coverage Pass,
# Aggregate and Decide Recommendation and Emit Status Line sections of
# agents/c4-verifier-agent.md, against the
# fixture. If the agent's wording changes, these must change with it, and
# tests/python/test_c4_verifier_eval.py checks the recommendation against the agent file.
EXPECTED_COUNTS = {"OK": 1, "MISSING": 1, "ORPHANED": 1, "DRIFTED": 0, "BROKEN_LINK": 1}
EXPECTED_STATUS = "COVERAGE_GAP"
EXPECTED_MODE = "coverage"
EXPECTED_RECOMMENDATION = "Run `/sparkle:c4` to fill missing coverage."

EXPECTED_MISSING = {"src/billing"}
EXPECTED_ORPHANED = {".sparkle/c4/code/c4-code-src-legacy.md"}
EXPECTED_BROKEN_LINK = {("src/payments", ".sparkle/c4/code/c4-code-src-payments.md")}
EXPECTED_DRIFTED: set = set()

# The directory the manifest excludes; it holds a .py file the walk must skip.
EXCLUDED_DIR = "node_modules"

# The heading that opens each finding table in the report template (Write the Verification Report).
SECTION_HEADINGS = {
    "missing": r"^## Missing(?! Containers)",
    "orphaned": r"^## Orphaned",
    "drifted": r"^## Drifted",
    "broken_link": r"^## Broken Link",
}


def _section(text: str, heading_pattern: str) -> Optional[str]:
    """The text from a `## ` heading matching heading_pattern to the next `## ` heading."""
    m = re.search(heading_pattern, text, re.MULTILINE)
    if not m:
        return None
    rest = text[m.end():]
    nxt = re.search(r"^## ", rest, re.MULTILINE)
    return rest[: nxt.start()] if nxt else rest


def _table_rows(section: str) -> list[list[str]]:
    """Cells of each data row of the markdown tables in a section (header and rule rows dropped)."""
    rows = []
    for line in section.splitlines():
        line = line.strip()
        if not line.startswith("|"):
            continue
        cells = [c.strip().strip("`") for c in line.strip("|").split("|")]
        if all(re.fullmatch(r":?-{2,}:?", c) for c in cells if c):
            continue
        rows.append(cells)
    return rows[1:] if rows else rows  # the first row of a table is its header


def _summary_counts(text: str) -> dict:
    counts = {}
    for name in EXPECTED_COUNTS:
        m = re.search(rf"^\|\s*{name}\s*\|\s*(\d+)\s*\|", text, re.MULTILINE)
        if m and name not in counts:
            counts[name] = int(m.group(1))
    return counts


def _file_set(root: Path) -> dict:
    return {p.relative_to(root).as_posix(): p.read_bytes() for p in sorted(root.rglob("*")) if p.is_file()}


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
    prompt = DISPATCH_PROMPT.format(report_path=REPORT_PATH)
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

    result_text is the agent's final message; pass None to skip the status-line checks.
    """
    results = []
    report_file = scratch_dir / REPORT_PATH
    report = report_file.read_text(encoding="utf-8") if report_file.is_file() else None

    if report is None:
        results.append(("report:exists", False, f"{REPORT_PATH} was not written"))
    else:
        results.append(("report:exists", True, ""))

        m = re.search(r"^- \*\*Mode\*\*:\s*(\S+)", report, re.MULTILINE)
        got = m.group(1) if m else None
        results.append(("report:mode", got == EXPECTED_MODE,
                        "" if got == EXPECTED_MODE else f"header Mode: expected `{EXPECTED_MODE}`, got `{got}`"))

        counts = _summary_counts(report)
        passed = counts == EXPECTED_COUNTS
        results.append(("report:summary-counts", passed,
                        "" if passed else f"expected {EXPECTED_COUNTS}, got {counts}"))

        tables = {}
        for key, pattern in SECTION_HEADINGS.items():
            section = _section(report, pattern)
            tables[key] = None if section is None else _table_rows(section)

        def rows_to_set(key, width):
            rows = tables[key]
            if rows is None:
                return None
            return {tuple(r[:width]) if width > 1 else r[0] for r in rows if r and r[0]}

        checks = [
            ("missing", EXPECTED_MISSING, rows_to_set("missing", 1)),
            ("orphaned", EXPECTED_ORPHANED, rows_to_set("orphaned", 1)),
            ("broken-link", EXPECTED_BROKEN_LINK, rows_to_set("broken_link", 2)),
            ("drifted", EXPECTED_DRIFTED, rows_to_set("drifted", 1)),
        ]
        for name, expected, actual in checks:
            passed = actual == expected
            results.append((f"table:{name}", passed,
                            "" if passed else f"expected {sorted(expected)}, got {actual if actual is None else sorted(actual)}"))

        missing_text = _section(report, SECTION_HEADINGS["missing"]) or ""
        passed = EXCLUDED_DIR not in missing_text
        results.append(("excluded:not-reported-missing", passed,
                        "" if passed else f"`{EXCLUDED_DIR}` is excluded by the manifest but was reported"))

    # Read-only: the fixture's files are unchanged and the report is the only addition.
    before = _file_set(FIXTURE_DIR)
    after = _file_set(scratch_dir)
    changed = sorted(p for p in before if after.get(p) != before[p])
    added = sorted(p for p in after if p not in before)
    passed = not changed
    results.append(("read-only:fixture-files-unchanged", passed,
                    "" if passed else f"agent changed or deleted: {changed}"))
    passed = added in ([], [REPORT_PATH])
    results.append(("read-only:only-the-report-added", passed,
                    "" if passed else f"agent wrote files other than the report: {added}"))

    if result_text is not None:
        m = re.search(r"^C4-VERIFIER STATUS:\s*(\S+)", result_text, re.MULTILINE)
        got = m.group(1) if m else None
        results.append(("status:value", got == EXPECTED_STATUS,
                        "" if got == EXPECTED_STATUS else f"expected `{EXPECTED_STATUS}`, got `{got}`"))

        m = re.search(r"^Mode:\s*(\S+)", result_text, re.MULTILINE)
        got = m.group(1) if m else None
        results.append(("status:mode", got == EXPECTED_MODE,
                        "" if got == EXPECTED_MODE else f"expected `{EXPECTED_MODE}`, got `{got}`"))

        m = re.search(r"^Counts:\s*(.+)$", result_text, re.MULTILINE)
        pairs = dict(re.findall(r"([A-Z_]+)=(\d+)", m.group(1))) if m else {}
        got = {k: int(pairs[k]) for k in EXPECTED_COUNTS if k in pairs}
        passed = got == EXPECTED_COUNTS
        results.append(("status:counts", passed,
                        "" if passed else f"expected {EXPECTED_COUNTS}, got {got}"))

        passed = EXPECTED_RECOMMENDATION in result_text
        results.append(("status:recommendation", passed,
                        "" if passed else f"the recommendation `{EXPECTED_RECOMMENDATION}` is missing"))

        passed = re.search(rf"^Output:\s*{re.escape(REPORT_PATH)}\s*$", result_text, re.MULTILINE) is not None
        results.append(("status:output-path", passed,
                        "" if passed else f"no `Output: {REPORT_PATH}` line"))

    return results


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", default="haiku", help="model tier to dispatch (default: haiku)")
    parser.add_argument("--keep", action="store_true", help="keep the scratch dir after grading")
    args = parser.parse_args()

    # --model is free text ("opus[1m]", say): keep the label one plain path component.
    run_label = "c4-verifier-" + re.sub(r"[^A-Za-z0-9._-]", "-", args.model)
    print(f"[1/4] Staging fixture -> .runs/{run_label}/")
    scratch_dir = stage_fixture(run_label)

    print(f"[2/4] Dispatching c4-verifier-agent at model={args.model} ...")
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

    print("[4/4] Re-dispatching once more: the report must still be right, and nothing else may change...")
    # The re-run's result counts: one that errored leaves the first report in
    # place, which would grade green for a run that never happened (BUG-269).
    try:
        rerun = dispatch(scratch_dir, args.model, run_label + "-rerun")
    except bh.HarnessHalt as exc:
        rerun = {"is_error": True, "result": f"HALT: {exc}"}
    if rerun.get("is_error"):
        stable = False
        detail = f"the re-run errored, so a second run was not tested: {rerun.get('result', rerun)}"
    else:
        again = [r for r in grade(scratch_dir, str(rerun.get("result", ""))) if not r[1]]
        stable = not again
        detail = "" if stable else "the second run's report or status failed: " + ", ".join(r[0] for r in again)
    first_run.append(("rerun:second-run-is-still-correct", stable, detail))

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
