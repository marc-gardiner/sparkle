"""Tests for templates/claude_transcript_to_md.py (ROADMAP.md Phase 13).

No mocking of the module's own logic — subprocess-backed functions
(get_repo_root, get_git_metadata) run against a real throwaway git repo,
matching the convention tests/README.md sets for the shell suite.
"""

import json
import subprocess
from pathlib import Path

import pytest

import claude_transcript_to_md as ctm


# ---------------------------------------------------------------------------
# trim_long_output
# ---------------------------------------------------------------------------

class TestTrimLongOutput:
    def test_short_text_is_untouched(self):
        text = "line1\nline2\nline3"
        trimmed, was_trimmed = ctm.trim_long_output(text, max_lines=200)
        assert trimmed == text
        assert was_trimmed is False

    def test_exactly_at_boundary_is_untouched(self):
        # len(lines) <= max_lines * 2 must NOT trim
        lines = [f"line{i}" for i in range(10)]
        text = "\n".join(lines)
        trimmed, was_trimmed = ctm.trim_long_output(text, max_lines=5)
        assert trimmed == text
        assert was_trimmed is False

    def test_over_boundary_trims_first_and_last(self):
        lines = [f"line{i}" for i in range(21)]
        text = "\n".join(lines)
        trimmed, was_trimmed = ctm.trim_long_output(text, max_lines=5)
        assert was_trimmed is True
        assert "line0" in trimmed
        assert "line4" in trimmed
        assert "line16" in trimmed
        assert "line20" in trimmed
        assert "line10" not in trimmed  # squarely in the omitted middle
        assert "[11 lines omitted]" in trimmed

    def test_empty_text(self):
        trimmed, was_trimmed = ctm.trim_long_output("", max_lines=5)
        assert trimmed == ""
        assert was_trimmed is False


# ---------------------------------------------------------------------------
# extract_task_slugs
# ---------------------------------------------------------------------------

def _user_event(text):
    return {"type": "user", "message": {"role": "user", "content": text}}


def _assistant_event(text):
    return {
        "type": "assistant",
        "message": {"role": "assistant", "content": [{"type": "text", "text": text}]},
    }


class TestExtractTaskSlugs:
    def test_task_file_path_pattern(self):
        events = [_user_event("see .sparkle/tasks/fix-login-bug.md for details")]
        assert ctm.extract_task_slugs(events) == ["fix-login-bug"]

    def test_branch_name_pattern(self):
        events = [_user_event("working on feature/add-oauth right now")]
        assert ctm.extract_task_slugs(events) == ["add-oauth"]

    def test_task_branch_pattern(self):
        events = [_user_event("checked out task/typo-fix")]
        assert ctm.extract_task_slugs(events) == ["typo-fix"]

    def test_sparkle_command_pattern(self):
        events = [_assistant_event("running /sparkle:build my-slug now")]
        assert ctm.extract_task_slugs(events) == ["my-slug"]

    def test_bare_kebab_word_is_not_a_slug(self):
        # No task-file path, no branch prefix, no sparkle command — just a
        # kebab-case word in prose. Must NOT be picked up (unambiguous-context rule).
        events = [_user_event("please use kebab-case for the variable name")]
        assert ctm.extract_task_slugs(events) == []

    def test_dedup_preserves_first_occurrence_order(self):
        events = [
            _user_event("/sparkle:plan alpha-task"),
            _assistant_event("/sparkle:build beta-task"),
            _user_event("/sparkle:archive alpha-task"),
        ]
        assert ctm.extract_task_slugs(events) == ["alpha-task", "beta-task"]

    def test_ignores_non_user_assistant_events(self):
        events = [{"type": "system", "message": {"content": ".sparkle/tasks/ignored.md"}}]
        assert ctm.extract_task_slugs(events) == []

    def test_string_content_form(self):
        events = [{"type": "user", "message": {"role": "user", "content": ".sparkle/tasks/string-form.md"}}]
        assert ctm.extract_task_slugs(events) == ["string-form"]


# ---------------------------------------------------------------------------
# format_tool_call / format_tool_result
# ---------------------------------------------------------------------------

class TestFormatToolCall:
    def test_wraps_json_block(self):
        out = ctm.format_tool_call({"name": "Read", "input": {"file": "x.py"}})
        assert out.startswith("```json\n")
        assert out.endswith("\n```")
        assert '"name": "Read"' in out


class TestFormatToolResult:
    def test_exit_code_and_stdout(self):
        result = {"name": "Bash", "result": {"exit_code": 0, "stdout": "ok\n"}}
        out = ctm.format_tool_result(result)
        assert "**Tool**: `Bash`" in out
        assert "**Exit Code**: 0" in out
        assert "**Stdout**:" in out
        assert "ok" in out

    def test_stderr_included_when_present(self):
        result = {"name": "Bash", "result": {"stderr": "boom"}}
        out = ctm.format_tool_result(result)
        assert "**Stderr**:" in out
        assert "boom" in out

    def test_empty_stdout_omitted(self):
        result = {"name": "Bash", "result": {"stdout": ""}}
        out = ctm.format_tool_result(result)
        assert "**Stdout**:" not in out

    def test_generic_dict_result_falls_back_to_result_block(self):
        result = {"name": "Custom", "result": {"foo": "bar"}}
        out = ctm.format_tool_result(result)
        assert "**Result**:" in out
        assert '"foo": "bar"' in out

    def test_plain_string_result(self):
        result = {"name": "Custom", "result": "just a string"}
        out = ctm.format_tool_result(result)
        assert "**Result**: just a string" in out

    def test_missing_tool_name_defaults_to_unknown(self):
        out = ctm.format_tool_result({"result": {}})
        assert "`unknown`" in out


# ---------------------------------------------------------------------------
# parse_transcript
# ---------------------------------------------------------------------------

class TestParseTranscript:
    def test_valid_jsonl(self, tmp_path):
        path = tmp_path / "t.jsonl"
        path.write_text(
            '{"type": "user", "message": {"role": "user", "content": "hi"}}\n'
            '{"type": "assistant", "message": {"role": "assistant", "content": "hey"}}\n'
        )
        events = ctm.parse_transcript(path)
        assert len(events) == 2
        assert events[0]["type"] == "user"
        assert events[1]["type"] == "assistant"

    def test_blank_lines_skipped(self, tmp_path):
        path = tmp_path / "t.jsonl"
        path.write_text('{"type": "user", "message": {}}\n\n\n')
        events = ctm.parse_transcript(path)
        assert len(events) == 1

    def test_malformed_line_becomes_parse_error_event(self, tmp_path):
        path = tmp_path / "t.jsonl"
        path.write_text('{"type": "user"\n{"type": "assistant", "message": {}}\n')
        events = ctm.parse_transcript(path)
        assert events[0]["type"] == "parse_error"
        assert events[0]["line_number"] == 1
        # the well-formed second line still parses despite the first failing
        assert events[1]["type"] == "assistant"

    def test_missing_file_becomes_file_error_event(self, tmp_path):
        path = tmp_path / "does-not-exist.jsonl"
        events = ctm.parse_transcript(path)
        assert len(events) == 1
        assert events[0]["type"] == "file_error"
        assert str(path) == events[0]["path"]


# ---------------------------------------------------------------------------
# group_into_turns
# ---------------------------------------------------------------------------

class TestGroupIntoTurns:
    def test_simple_user_then_assistant(self):
        events = [
            {"type": "user", "message": {"role": "user", "content": "hello"}},
            {"type": "assistant", "message": {"role": "assistant", "content": "hi there"}},
        ]
        turns, unknown = ctm.group_into_turns(events)
        assert len(turns) == 2
        assert turns[0]["role"] == "user"
        assert turns[0]["text"] == "hello"
        assert turns[1]["role"] == "assistant"
        assert turns[1]["text"] == "hi there"
        assert unknown == []

    def test_tool_use_captured_as_tool_call(self):
        events = [
            {
                "type": "assistant",
                "message": {
                    "role": "assistant",
                    "content": [
                        {"type": "text", "text": "running a tool"},
                        {"type": "tool_use", "name": "Bash", "input": {"command": "ls"}},
                    ],
                },
            }
        ]
        turns, _ = ctm.group_into_turns(events)
        assert len(turns) == 1
        assert turns[0]["text"] == "running a tool"
        assert len(turns[0]["tool_calls"]) == 1
        assert turns[0]["tool_calls"][0]["name"] == "Bash"

    def test_tool_result_attaches_to_current_turn(self):
        events = [
            {
                "type": "assistant",
                "message": {
                    "role": "assistant",
                    "content": [{"type": "tool_use", "name": "Bash", "input": {}}],
                },
            },
            {
                "type": "user",
                "message": {
                    "role": "user",
                    "content": [{"type": "tool_result", "tool_use_id": "t1", "content": "ok"}],
                },
            },
        ]
        turns, unknown = ctm.group_into_turns(events)
        assert len(turns) == 1  # the tool-result message did not open a new turn
        assert len(turns[0]["tool_results"]) == 1
        assert unknown == []

    def test_tool_result_with_no_current_turn_is_unknown(self):
        events = [
            {
                "type": "user",
                "message": {
                    "role": "user",
                    "content": [{"type": "tool_result", "tool_use_id": "t1", "content": "ok"}],
                },
            }
        ]
        turns, unknown = ctm.group_into_turns(events)
        # No prior turn to attach to; falls through to a normal (empty) user turn.
        assert len(turns) == 1
        assert turns[0]["tool_results"] == []

    def test_thinking_blocks_captured(self):
        events = [
            {
                "type": "assistant",
                "message": {
                    "role": "assistant",
                    "content": [{"type": "thinking", "thinking": "pondering"}],
                },
            }
        ]
        turns, _ = ctm.group_into_turns(events)
        assert turns[0]["thinking"] == "pondering"

    def test_known_non_conversational_events_skipped_silently(self):
        events = [
            {"type": "file-history-snapshot"},
            {"type": "progress"},
            {"type": "system"},
        ]
        turns, unknown = ctm.group_into_turns(events)
        assert turns == []
        assert unknown == []

    def test_truly_unknown_event_type_collected(self):
        events = [{"type": "mystery-event", "payload": 1}]
        turns, unknown = ctm.group_into_turns(events)
        assert turns == []
        assert unknown == [{"type": "mystery-event", "payload": 1}]

    def test_event_with_invalid_role_is_unknown(self):
        events = [{"type": "user", "message": {"role": "not-a-role", "content": "x"}}]
        turns, unknown = ctm.group_into_turns(events)
        assert turns == []
        assert len(unknown) == 1

    def test_final_open_turn_is_flushed(self):
        events = [{"type": "user", "message": {"role": "user", "content": "last"}}]
        turns, _ = ctm.group_into_turns(events)
        assert len(turns) == 1
        assert turns[0]["text"] == "last"


# ---------------------------------------------------------------------------
# generate_markdown
# ---------------------------------------------------------------------------

class TestGenerateMarkdown:
    def _base_args(self, **overrides):
        args = dict(
            session_id="sess-123",
            transcript_path=Path("/tmp/transcript.jsonl"),
            repo_root=Path("/repo"),
            git_metadata={"branch": "main", "commit": "abc123", "dirty": False},
            events=[],
            task_slugs=None,
        )
        args.update(overrides)
        return args

    def test_header_fields_present(self):
        md = ctm.generate_markdown(**self._base_args())
        assert "**Session ID**: `sess-123`" in md
        assert "**Git Branch**: `main`" in md
        assert "**Git Commit**: `abc123`" in md
        assert "**Working Tree Dirty**: False" in md
        assert f"**Schema Version**: {ctm.SCHEMA_VERSION}" in md

    def test_task_slugs_rendered_when_present(self):
        md = ctm.generate_markdown(**self._base_args(task_slugs=["a", "b"]))
        assert "**Task Slugs**: `a`, `b`" in md

    def test_task_slugs_omitted_when_empty(self):
        md = ctm.generate_markdown(**self._base_args(task_slugs=[]))
        assert "**Task Slugs**" not in md

    def test_turns_rendered_in_order(self):
        events = [
            {"type": "user", "message": {"role": "user", "content": "first"}},
            {"type": "assistant", "message": {"role": "assistant", "content": "second"}},
        ]
        md = ctm.generate_markdown(**self._base_args(events=events))
        assert md.index("## Turn 1") < md.index("first") < md.index("## Turn 2") < md.index("second")

    def test_unknown_events_appendix(self):
        events = [{"type": "mystery", "payload": 1}]
        md = ctm.generate_markdown(**self._base_args(events=events))
        assert "## Appendix: Unknown Events" in md
        assert '"type": "mystery"' in md

    def test_no_appendix_when_no_unknown_events(self):
        md = ctm.generate_markdown(**self._base_args(events=[]))
        assert "Appendix" not in md


# ---------------------------------------------------------------------------
# make_relative_to_home
# ---------------------------------------------------------------------------

class TestMakeRelativeToHome:
    def test_path_inside_home_is_shortened(self, monkeypatch, tmp_path):
        monkeypatch.setattr(Path, "home", classmethod(lambda cls: tmp_path))
        inside = tmp_path / "sub" / "file.md"
        assert ctm.make_relative_to_home(inside) == "~/sub/file.md"

    def test_path_outside_home_is_unchanged(self, monkeypatch, tmp_path):
        monkeypatch.setattr(Path, "home", classmethod(lambda cls: tmp_path / "home"))
        outside = Path("/var/log/other.md")
        assert ctm.make_relative_to_home(outside) == str(outside)


# ---------------------------------------------------------------------------
# get_repo_root / get_git_metadata — real throwaway git repos, no mocking
# ---------------------------------------------------------------------------

def _run(cmd, cwd):
    subprocess.run(cmd, cwd=cwd, check=True, capture_output=True, text=True)


@pytest.fixture
def git_repo(tmp_path, monkeypatch):
    repo = tmp_path / "repo"
    repo.mkdir()
    _run(["git", "init", "-q"], cwd=repo)
    _run(["git", "config", "user.email", "test@example.com"], cwd=repo)
    _run(["git", "config", "user.name", "Test"], cwd=repo)
    (repo / "README.md").write_text("hello\n")
    _run(["git", "add", "README.md"], cwd=repo)
    _run(["git", "commit", "-q", "-m", "initial"], cwd=repo)
    monkeypatch.chdir(repo)
    return repo


class TestGetRepoRoot:
    def test_inside_git_repo(self, git_repo):
        assert ctm.get_repo_root().resolve() == git_repo.resolve()

    def test_outside_git_repo_falls_back_to_cwd(self, tmp_path, monkeypatch):
        outside = tmp_path / "not-a-repo"
        outside.mkdir()
        monkeypatch.chdir(outside)
        assert ctm.get_repo_root() == Path.cwd()


class TestGetGitMetadata:
    def test_clean_repo(self, git_repo):
        meta = ctm.get_git_metadata()
        assert meta["dirty"] is False
        assert meta["commit"] != "unknown"
        assert len(meta["commit"]) == 40

    def test_dirty_repo(self, git_repo):
        (git_repo / "README.md").write_text("modified\n")
        meta = ctm.get_git_metadata()
        assert meta["dirty"] is True

    def test_outside_git_repo_returns_unknown(self, tmp_path, monkeypatch):
        outside = tmp_path / "not-a-repo"
        outside.mkdir()
        monkeypatch.chdir(outside)
        meta = ctm.get_git_metadata()
        assert meta["branch"] == "unknown"
        assert meta["commit"] == "unknown"
        assert meta["dirty"] is False
