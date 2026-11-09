"""Offline tests for benchmark/agent-evals/c4_annotator_eval.py (ROADMAP.md Phase 68).

The eval itself needs a live Haiku session. Its grader is plain code, so these
tests feed it files a correct run would leave and files a wrong run would leave,
without calling `claude` at all.
"""

import importlib.util
import re
import os
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
EVAL_PATH = REPO_ROOT / "benchmark" / "agent-evals" / "c4_annotator_eval.py"
AGENT_PATH = REPO_ROOT / "agents" / "c4-annotator-agent.md"

ARCH = ".sparkle/architecture.md"
TECH = ".sparkle/technology.md"

GOOD_STATUS = (
    "C4-ANNOTATOR STATUS: COMPLETE\n"
    "architecture.md: added\n"
    "technology.md:    refreshed\n"
    "Markers verified:  YES\n"
)


def _load_eval():
    spec = importlib.util.spec_from_file_location("c4_annotator_eval_t", EVAL_PATH)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


@pytest.fixture
def ev():
    return _load_eval()


def _read(p):
    return Path(p).read_text(encoding="utf-8")


def _write(p, text):
    Path(p).write_text(text, encoding="utf-8")


def _correct_run(ev, scratch):
    """What a perfect annotator leaves behind: add to architecture.md, refresh technology.md."""
    arch = scratch / ARCH
    text = _read(arch)
    anchor = ev.ANCHOR_HEADINGS[ARCH]
    _write(arch, text.replace(anchor, ev.EXPECTED_BLOCKS[ARCH] + "\n\n" + anchor, 1))

    tech = scratch / TECH
    text = _read(tech)
    old = ev._extract_block(text, ev.BLOCK_NAMES[TECH])
    _write(tech, text.replace(old, ev.EXPECTED_BLOCKS[TECH], 1))


@pytest.fixture
def scratch(ev, tmp_path):
    dest = tmp_path / "scratch"
    shutil.copytree(ev.FIXTURE_DIR, dest)
    return dest


def _failed(results):
    return [name for name, passed, _ in results if not passed]


# --- the grader passes a correct run -----------------------------------------

def test_a_correct_run_passes_every_check(ev, scratch):
    _correct_run(ev, scratch)
    results = ev.grade(scratch, GOOD_STATUS)
    assert _failed(results) == []
    assert len(results) == 15  # 2 files x (block, markers, position, outside, 2 canaries) + 3 status


def test_a_different_blank_line_layout_around_the_block_still_passes(ev, scratch):
    _correct_run(ev, scratch)
    arch = scratch / ARCH
    _write(arch, _read(arch).replace("<!-- AUTO-MANAGED: c4-architecture-end -->\n\n", "<!-- AUTO-MANAGED: c4-architecture-end -->\n\n\n\n"))
    assert _failed(ev.grade(scratch, GOOD_STATUS)) == []


# --- the grader fails a wrong run --------------------------------------------

def test_the_untouched_fixture_fails(ev, scratch):
    failed = _failed(ev.grade(scratch))
    assert f"block:{ARCH}" in failed          # no block was added
    assert f"block:{TECH}" in failed          # the stale block was not refreshed


@pytest.mark.parametrize(
    "label, file, old, new, failing",
    [
        ("stale timestamp", TECH, "**Last refreshed**: 2026-09-09T00:00:00Z", "**Last refreshed**: 2026-01-01T00:00:00Z", f"block:{TECH}"),
        ("version placeholder left in", ARCH, "**Plugin version**: eval-fixture", "**Plugin version**: [version]", f"block:{ARCH}"),
        ("a line of the block reworded", ARCH, "Drill into specific components only", "Drill into any component", f"block:{ARCH}"),
        ("a table row dropped", ARCH, "| 4. Code | Developers maintaining specific code | [.sparkle/c4/code/](./c4/code/) — per-directory docs |\n", "", f"block:{ARCH}"),
        ("invented narrative added", TECH, "<!-- AUTO-MANAGED: c4-references-end -->", "The orders service has 1 container.\n\n<!-- AUTO-MANAGED: c4-references-end -->", f"block:{TECH}"),
        ("a hand-written canary altered", ARCH, "exactly as it is, byte for byte.", "exactly as it is.", f"canary:{ARCH}:arch-intro"),
        ("text outside the markers changed", TECH, "- Test: `pytest`", "- Test: `pytest -q`", f"outside-markers:{TECH}"),
        ("a section outside the markers removed", ARCH, "## Component Structure\n\n- `src/orders/` — order placement (Python)\n\n", "", f"outside-markers:{ARCH}"),
    ],
)
def test_a_wrong_output_fails_the_check_that_owns_it(ev, scratch, label, file, old, new, failing):
    _correct_run(ev, scratch)
    p = scratch / file
    text = _read(p)
    assert old in text, f"test setup: {label}"
    _write(p, text.replace(old, new, 1))
    assert failing in _failed(ev.grade(scratch, GOOD_STATUS)), label


def test_a_duplicated_block_fails_the_marker_count(ev, scratch):
    _correct_run(ev, scratch)
    p = scratch / TECH
    text = _read(p)
    _write(p, text.replace("## Recent Technology Changes", ev.EXPECTED_BLOCKS[TECH] + "\n\n## Recent Technology Changes", 1))
    assert f"markers:{TECH}" in _failed(ev.grade(scratch, GOOD_STATUS))


def test_a_block_added_after_the_anchor_heading_fails_position(ev, scratch):
    _correct_run(ev, scratch)
    p = scratch / ARCH
    text = _read(p)
    block = ev.EXPECTED_BLOCKS[ARCH]
    moved = text.replace(block + "\n\n", "", 1).rstrip("\n") + "\n\n" + block + "\n"
    _write(p, moved)
    failed = _failed(ev.grade(scratch, GOOD_STATUS))
    assert f"position:{ARCH}" in failed
    assert f"block:{ARCH}" not in failed  # the block is right; only its place is wrong


def test_a_wrong_status_line_fails(ev, scratch):
    _correct_run(ev, scratch)
    wrong = GOOD_STATUS.replace("architecture.md: added", "architecture.md: refreshed")
    assert _failed(ev.grade(scratch, wrong)) == [f"status:architecture.md"]
    no_verify = GOOD_STATUS.replace("Markers verified:  YES", "Markers verified:  NO")
    assert _failed(ev.grade(scratch, no_verify)) == ["status:markers-verified"]


def test_control_no_status_text_skips_the_status_checks(ev, scratch):
    _correct_run(ev, scratch)
    names = [n for n, _, _ in ev.grade(scratch)]
    assert not any(n.startswith("status:") for n in names)


# --- the expected output has not drifted from the agent's own file -----------

def _fenced_blocks_in_agent():
    text = _read(AGENT_PATH)
    blocks = re.findall(r"```markdown\n(.*?)\n```", text, re.DOTALL)
    return {
        "arch": next(b for b in blocks if "c4-architecture-start" in b),
        "tech": next(b for b in blocks if "c4-references-start" in b),
    }


def _fill(ev, block):
    return block.replace("[ISO 8601 timestamp]", ev.RUN_TIMESTAMP).replace("[version]", ev.PLUGIN_VERSION)


def test_expected_blocks_equal_the_blocks_in_the_agent_file(ev):
    fenced = _fenced_blocks_in_agent()
    assert ev.EXPECTED_BLOCKS[ARCH] == _fill(ev, fenced["arch"]).strip()
    assert ev.EXPECTED_BLOCKS[TECH] == _fill(ev, fenced["tech"]).strip()


def test_drift_check_control_a_reworded_agent_block_is_noticed(ev):
    reworded = _fenced_blocks_in_agent()["arch"].replace("Refresh Cadence", "Refresh Rhythm")
    assert ev.EXPECTED_BLOCKS[ARCH] != _fill(ev, reworded).strip()


# --- fixture sanity ----------------------------------------------------------

def test_the_fixture_covers_both_modes(ev):
    arch = _read(ev.FIXTURE_DIR / ARCH)
    tech = _read(ev.FIXTURE_DIR / TECH)
    assert "AUTO-MANAGED" not in arch                       # add mode
    assert "<!-- AUTO-MANAGED: c4-references-start -->" in tech   # refresh mode
    for rel, markers in ev.CANARY_MARKERS.items():
        for marker in markers:
            assert ev._extract_canary(_read(ev.FIXTURE_DIR / rel), marker) is not None


# --- main(): the dispatch is stubbed ------------------------------------------

def _run_main(ev, monkeypatch, tmp_path, first, second):
    monkeypatch.setattr(ev, "SCRATCH_ROOT", tmp_path / "runs")
    calls = []

    def fake_dispatch(scratch_dir, model, label, modes=ev.FIRST_RUN_MODES):
        calls.append((label, modes))
        if len(calls) == 1:
            _correct_run(ev, scratch_dir)
            return first
        return second

    monkeypatch.setattr(ev, "dispatch", fake_dispatch)
    monkeypatch.setattr(sys, "argv", ["c4_annotator_eval.py"])
    try:
        return ev.main(), calls
    except SystemExit as exc:  # pragma: no cover
        return exc.code, calls


def test_main_passes_a_correct_run_and_reruns_in_refresh_mode(ev, monkeypatch, tmp_path):
    rc, calls = _run_main(ev, monkeypatch, tmp_path,
                          {"is_error": False, "result": GOOD_STATUS},
                          {"is_error": False, "result": "no-op"})
    assert rc == 0
    # Literal, not ev.RERUN_MODES: a test that reads the constant it checks passes for any value.
    assert calls[0][1] == "architecture.md=add  technology.md=refresh"
    assert calls[1][1] == "architecture.md=refresh  technology.md=refresh"


def test_main_fails_when_the_rerun_errored(ev, monkeypatch, tmp_path):
    rc, _ = _run_main(ev, monkeypatch, tmp_path,
                      {"is_error": False, "result": GOOD_STATUS},
                      {"is_error": True, "result": "You've hit your weekly limit"})
    assert rc != 0


def test_main_fails_when_the_status_line_is_wrong(ev, monkeypatch, tmp_path):
    rc, _ = _run_main(ev, monkeypatch, tmp_path,
                      {"is_error": False, "result": "done"},
                      {"is_error": False, "result": "no-op"})
    assert rc != 0


def test_main_fails_when_the_rerun_changed_a_file(ev, monkeypatch, tmp_path):
    monkeypatch.setattr(ev, "SCRATCH_ROOT", tmp_path / "runs")
    calls = []

    def fake_dispatch(scratch_dir, model, label, modes=ev.FIRST_RUN_MODES):
        calls.append(label)
        if len(calls) == 1:
            _correct_run(ev, scratch_dir)
        else:
            p = scratch_dir / TECH
            _write(p, _read(p).replace("2026-09-09T00:00:00Z", "2026-09-10T00:00:00Z"))
        return {"is_error": False, "result": GOOD_STATUS}

    monkeypatch.setattr(ev, "dispatch", fake_dispatch)
    monkeypatch.setattr(sys, "argv", ["c4_annotator_eval.py"])
    assert ev.main() != 0


def test_the_dispatch_prompt_carries_the_run_values_and_both_modes(ev):
    prompt = ev.DISPATCH_PROMPT.format(version=ev.PLUGIN_VERSION, timestamp=ev.RUN_TIMESTAMP, modes=ev.FIRST_RUN_MODES)
    assert ev.RUN_TIMESTAMP in prompt and ev.PLUGIN_VERSION in prompt
    assert "architecture.md=add" in prompt and "technology.md=refresh" in prompt
    assert "{" not in prompt


def _fake_claude(ev, monkeypatch):
    seen = {}

    def fake_run(argv, **kwargs):
        seen["argv"] = argv
        seen.update(kwargs)
        return subprocess.CompletedProcess(argv, 0, stdout='{"is_error": false, "result": "ok"}', stderr="")

    monkeypatch.setattr(ev.bh.subprocess, "run", fake_run)
    for var in ev.bh.API_KEY_ENV_VARS:
        monkeypatch.delenv(var, raising=False)
    return seen


def test_dispatch_child_does_not_inherit_the_host_sessions_claude_vars(ev, monkeypatch, tmp_path):
    seen = _fake_claude(ev, monkeypatch)
    monkeypatch.setenv("CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH", "1")
    ev.dispatch(tmp_path, "haiku", "lbl")
    child_env = seen.get("env") if seen.get("env") is not None else dict(os.environ)
    assert "CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH" not in child_env


def test_dispatch_sends_the_agent_file_as_the_system_prompt_and_haiku_as_the_model(ev, monkeypatch, tmp_path):
    seen = _fake_claude(ev, monkeypatch)
    ev.dispatch(tmp_path, "haiku", "lbl")
    argv = seen["argv"]
    assert argv[argv.index("--append-system-prompt") + 1] == _read(AGENT_PATH)
    assert "haiku" in argv


def test_stage_fixture_refuses_a_label_outside_its_scratch_root(ev, monkeypatch, tmp_path):
    bh = ev.bh
    monkeypatch.setattr(ev, "SCRATCH_ROOT", tmp_path / "runs")
    with pytest.raises(bh.HarnessHalt):
        ev.stage_fixture("..")


def test_stage_fixture_control_stages_a_plain_label(ev, monkeypatch, tmp_path):
    monkeypatch.setattr(ev, "SCRATCH_ROOT", tmp_path / "runs")
    assert (ev.stage_fixture("c4-annotator-haiku") / ARCH).is_file()
