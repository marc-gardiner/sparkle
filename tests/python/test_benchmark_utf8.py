"""The benchmark reads every subprocess's output as UTF-8, on every platform.

Found 2026-09-27 on the second Hello World smoke run (`smoke-15e57402`): the
`reflect` turn finished its work, then harness.py crashed reading `claude`'s
reply. It captured with `text=True` and no `encoding=`, so on Windows Python
decoded the output with the locale's code page (cp1252). The reply held byte
0x8f — the last byte of a UTF-8 character such as "✏" (E2 9C 8F) — which cp1252
does not define. The decode failed in subprocess's reader thread, `stdout`
came back None, and `json.loads(None)` raised a TypeError that hid the cause.

Three kinds of test, because Linux CI decodes UTF-8 by default and cannot see
the bug directly:

* real subprocesses writing UTF-8 bytes — red on Windows without the fix;
* a fake executor that decodes the way Windows' default does — red everywhere;
* a source check that every text-mode call in benchmark/*.py names its
  encoding — red everywhere, and catches the next call someone adds.
"""

import ast
import json
import subprocess
import sys
from pathlib import Path
from types import SimpleNamespace

import pytest

import compare as bc
import harness as bh

BENCHMARK = Path(__file__).resolve().parent.parent.parent / "benchmark"

# "✏" is E2 9C 8F in UTF-8; 0x8f is undefined in cp1252, which is the failure.
PENCIL = "✏"

# A child process that writes raw UTF-8 bytes, whatever its own locale.
def _child_writing(text):
    code = (
        "import sys; sys.stdout.buffer.write("
        f"{text!r}.encode('utf-8')); sys.stdout.flush()"
    )
    return [sys.executable, "-c", code]


def _config(tmp_path):
    fixture = tmp_path / "fixture"
    (fixture / ".sparkle").mkdir(parents=True)
    (fixture / ".sparkle" / "sparkle-config.md").write_text(
        "worktree_root: {{WORKTREE_ROOT}}\n", encoding="utf-8"
    )
    return bh.RunConfig(
        label="utf8", fixture_dir=fixture, scratch_root=tmp_path / "runs",
        commands=[("task", "{slug}")],
    )


def _reply():
    return json.dumps({"result": f"done {PENCIL}", "is_error": False}, ensure_ascii=False)


# --- harness.py: the crash site -----------------------------------------------

def test_claude_reply_with_utf8_is_read_through_a_real_subprocess(tmp_path):
    """Red on Windows without the fix: the exact failure from smoke-15e57402."""
    def execute(argv, **kwargs):
        # Swap the `claude` argv for a child that prints a UTF-8 reply; keep
        # every keyword the harness chose, since those decide the decoding.
        return subprocess.run(_child_writing(_reply()), **kwargs)

    results = bh.run_lifecycle(_config(tmp_path), execute=execute)
    assert PENCIL in results[0].raw_result_text


def test_claude_reply_decodes_as_utf8_not_the_platform_default(tmp_path):
    """Red on every platform without the fix. The fake decodes the way
    subprocess does: with the caller's `encoding=`, or — when none is given —
    the Windows default, cp1252, which cannot decode this reply."""
    raw = _reply().encode("utf-8")

    def execute(argv, *, text=False, encoding=None, errors=None, **kwargs):
        assert text or encoding, "the harness parses the reply as text"
        stdout = raw.decode(encoding or "cp1252", errors or "strict")
        return SimpleNamespace(stdout=stdout, stderr="", returncode=0)

    results = bh.run_lifecycle(_config(tmp_path), execute=execute)
    assert PENCIL in results[0].raw_result_text


# --- harness.py: the git helper -----------------------------------------------

def test_harness_run_helper_reads_utf8(tmp_path):
    """Red on Windows without the fix. `_run` carries git's output — branch
    names, paths, commit subjects — any of which can hold non-ASCII text."""
    proc = bh._run(_child_writing(f"branch-{PENCIL}\n"), cwd=tmp_path)
    assert proc.stdout == f"branch-{PENCIL}\n"


# --- compare.py: the project's own test command ---------------------------------

@pytest.mark.filterwarnings("error::pytest.PytestUnhandledThreadExceptionWarning")
def test_quality_gate_reads_a_test_runner_printing_utf8(tmp_path):
    """Red on Windows without the fix. A project's test runner prints whatever
    its tests name — pytest's own summary uses non-ASCII on some terminals.

    quality_gate reads only the exit code, so a failed decode does not change
    its answer: it kills subprocess's reader thread, prints a traceback, and
    leaves stdout None. pytest reports that thread's exception as a warning;
    this test makes the warning a failure."""
    gate = bc.quality_gate(tmp_path, _child_writing(f"1 passed {PENCIL}\n"), {})
    assert gate["tests_passed"] is True


# --- the rule, checked in the source ------------------------------------------

def _text_mode_calls_without_encoding(path):
    """Every call in `path` passing text=True (or universal_newlines=True)
    with no encoding= keyword, as "file:line"."""
    found = []
    tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
    for node in ast.walk(tree):
        if not isinstance(node, ast.Call):
            continue
        kw = {k.arg: k.value for k in node.keywords if k.arg}
        text_mode = any(
            isinstance(kw.get(name), ast.Constant) and kw[name].value is True
            for name in ("text", "universal_newlines")
        )
        if text_mode and "encoding" not in kw:
            found.append(f"{path.name}:{node.lineno}")
    return found


def test_every_text_mode_call_in_benchmark_names_its_encoding():
    offenders = []
    for path in sorted(BENCHMARK.glob("*.py")):
        offenders += _text_mode_calls_without_encoding(path)
    assert offenders == [], (
        "text=True with no encoding= decodes with the platform code page "
        f"(cp1252 on Windows): {offenders}"
    )
