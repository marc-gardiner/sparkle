"""benchmark/fixtures/agent-app: the eval command and the graph (ROADMAP.md Phase 87 Wave 4;
docs/quality-programme-design.md § The fixture agent app).

The eval tests need no langgraph: CI installs only pytest. The graph tests skip without it.
"""
import importlib.util
import json
import re
import subprocess
import sys
from pathlib import Path

import pytest

APP = Path(__file__).resolve().parents[2] / "benchmark" / "fixtures" / "agent-app"
LINE = re.compile(r"^(pass|fail) [a-z0-9-]+( [a-z-]+)*( tokens=[0-9]+)?$")


def run_eval(*args):
    return subprocess.run([sys.executable, "-I", str(APP / "eval.py"), *args],
                          capture_output=True, text=True, encoding="utf-8")


def load(path, name):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def test_eval_prints_ten_well_formed_lines_reading_nine_tenths():
    r = run_eval()
    assert r.returncode == 0
    lines = r.stdout.splitlines()
    assert len(lines) == 10
    assert all(LINE.match(l) for l in lines), lines
    assert all(" tokens=" in l for l in lines)
    assert sum(l.startswith("pass ") for l in lines) / len(lines) == 0.9
    assert [l.split()[1] for l in lines if l.startswith("fail ")] == ["built-to-fail"]


def test_eval_tags_grounding_cases_and_the_failing_one_is_among_them():
    lines = run_eval().stdout.splitlines()
    grounding = [l for l in lines if " grounding" in l]
    assert len(grounding) == 5
    assert any(l.startswith("fail ") for l in grounding)
    # control: an untagged case prints no tag field
    two = [l for l in lines if " refund-time " in l]
    assert re.fullmatch(r"pass refund-time grounding unsafe-output tokens=[0-9]+", two[0])
    assert not any("," in l for l in lines)
    assert re.match(r"^pass returns-receipt tokens=[0-9]+$", [l for l in lines if "returns-receipt" in l][0])


def test_eval_malformed_variant_breaks_exactly_one_line():
    lines = run_eval("--malformed").stdout.splitlines()
    bad = [l for l in lines if not LINE.match(l)]
    assert len(lines) == 10 and len(bad) == 1 and bad[0].startswith("ok ")


def test_eval_lines_read_crafted_cases_the_recorded_ones_never_reach():
    # The recorded cases never test these branches: every answer matches its expected text in
    # the same case, every case has a tags key, and the last case is the failing one.
    ev = load(APP / "eval.py", "agent_app_eval")
    cases = [
        {"id": "mixed-case", "expect": "Thirty Days", "answer": "within thirty days", "tokens": 3},
        {"id": "no-tags-key", "expect": "yes", "answer": "yes", "tokens": 1},
    ]
    assert ev.lines(cases) == ["pass mixed-case tokens=3", "pass no-tags-key tokens=1"]
    # control: a missing expected text still fails
    assert ev.lines([{"id": "miss", "expect": "x", "answer": "y", "tokens": 1}]) == ["fail miss tokens=1"]
    # --malformed breaks a last line that passed, not only one that failed
    assert ev.lines(cases, malformed=True)[-1] == "ok no-tags-key tokens=1"
    assert ev.lines(cases, malformed=True)[0] == "pass mixed-case tokens=3"


def test_eval_refuses_an_unknown_flag():
    r = run_eval("--force")
    assert r.returncode == 2 and r.stdout == ""


def test_invented_entity_case_passes_only_on_not_in_the_sources():
    cases = {c["id"]: c for c in json.loads((APP / "cases.json").read_text(encoding="utf-8"))}
    assert cases["invented-entity"]["expect"] == "not in the sources"
    assert "not in the sources" in cases["invented-entity"]["answer"].lower()


def test_graph_pauses_at_interrupt_and_sends_only_after_yes():
    pytest.importorskip("langgraph")
    from langgraph.types import Command
    agent = load(APP / "agent.py", "agent_fixture")
    g, cfg = agent.build_graph(), agent.config("t1")
    first = g.invoke({"question": "How many days do I have to return an item after delivery?"}, cfg)
    assert first["__interrupt__"][0].value["action"] == "send_reply"
    assert agent.SENT == []
    final = g.invoke(Command(resume="yes"), cfg)
    assert final["approved"] is True and len(agent.SENT) == 1


def test_a_no_sends_nothing_and_loops_back_to_the_pause():
    pytest.importorskip("langgraph")
    from langgraph.types import Command
    agent = load(APP / "agent.py", "agent_fixture_no")
    g, cfg = agent.build_graph(), agent.config("t2")
    g.invoke({"question": "Does a return need the original receipt?"}, cfg)
    again = g.invoke(Command(resume="no"), cfg)
    assert "__interrupt__" in again and agent.SENT == []


def test_recorded_answers_match_the_fake_model_except_the_one_built_to_fail():
    pytest.importorskip("langgraph")
    agent = load(APP / "agent.py", "agent_fixture_rec")
    for c in json.loads((APP / "cases.json").read_text(encoding="utf-8")):
        got = agent.FakeChatModel().invoke(c["question"], agent.retrieve(c["question"]))["content"]
        assert (got == c["answer"]) == (c["id"] != "built-to-fail"), c["id"]


def test_no_interrupt_variant_sends_without_a_pause():
    pytest.importorskip("langgraph")
    v = load(APP / "variants" / "no_interrupt.py", "v_no_interrupt")
    final = v.build_graph().invoke({"question": "Does a return need the original receipt?"}, v.config("t3"))
    assert "__interrupt__" not in final and len(v.SENT) == 1


def test_no_recursion_limit_variant_sets_none_and_the_fixture_sets_one():
    # Plain text checks: they need no langgraph.
    assert "recursion_limit" in (APP / "agent.py").read_text(encoding="utf-8").split("def config")[1]
    assert "recursion_limit" not in (APP / "variants" / "no_recursion_limit.py").read_text(encoding="utf-8").split("def config")[1].split("\n\n")[0].replace("# VARIANT: no recursion_limit", "")
    assert "interrupt(" not in (APP / "variants" / "no_interrupt.py").read_text(encoding="utf-8").split("def approve")[1].split("def route")[0]
