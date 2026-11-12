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
import io
import re
import sys
from datetime import datetime as real_datetime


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
        events = [_user_event("working on fix/add-oauth right now")]
        assert ctm.extract_task_slugs(events) == ["add-oauth"]

    def test_task_prefix_is_not_a_branch_pattern(self):
        # Only scripts/lib/task-branch.sh's prefixes (the taxonomy's TYPE VALUES) make a task
        # branch: task/, wip/ and the old feature/ do not.
        events = [_user_event("checked out task/typo-fix, wip/typo-fix, feature/typo-fix")]
        assert ctm.extract_task_slugs(events) == []

    def test_every_type_prefix_is_a_branch_pattern(self):
        for t in ("feat", "fix", "refactor", "perf", "docs", "test", "build", "ci", "chore"):
            events = [_user_event(f"working on {t}/add-oauth right now")]
            assert ctm.extract_task_slugs(events) == ["add-oauth"], t

    def test_the_types_are_read_from_the_taxonomy(self):
        assert ctm.task_branch_types() == [
            "feat", "fix", "refactor", "perf", "docs", "test", "build", "ci", "chore"]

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

    def test_unknown_events_are_counted_by_type_not_dumped(self):
        # Was "dumped whole in an Unknown Events appendix" until BUG-260
        # (bug hunt 2026-11-06): non-conversational events are now one count
        # line per type.
        events = [{"type": "mystery", "payload": 1}, {"type": "mystery", "payload": 2}]
        md = ctm.generate_markdown(**self._base_args(events=events))
        assert "## Appendix: Skipped Events" in md
        assert "- `mystery`: 2" in md
        assert '"payload"' not in md

    def test_a_parse_error_is_still_shown(self):
        events = [{"type": "parse_error", "line_number": 3, "error": "bad", "raw_line": "{x"}]
        md = ctm.generate_markdown(**self._base_args(events=events))
        assert "## Appendix: Transcript Errors" in md
        assert '"line_number": 3' in md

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


# ===========================================================================
# Bug-hunt regression cases (bug hunt 2026-11-06, area D)
#
# Each case asserted the CORRECT behaviour of a defect that was still there,
# so it was red until its fix landed; each keeps its BUG id, the comment on
# what was wrong, and a control (tests/README.md, "Bug-hunt cases").
#
# The transcript shapes are copied from real Claude Code 2.1.318 transcripts
# (2026-11-05): a slash command is a user message whose content is
# `<command-message>...</command-message>\n<command-name>/sparkle:x</command-name>\n
# <command-args>...</command-args>`, followed by a user event with
# `"isMeta": true` whose text is the command file's own Markdown.
# ===========================================================================

def _repo(tmp_path, task_slugs=()):
    """A git repo with .sparkle/tasks/<slug>.md for each real task, so a fix that
    keeps only slugs the project actually has still passes."""
    repo = tmp_path / "repo"
    (repo / ".sparkle" / "tasks").mkdir(parents=True)
    for slug in task_slugs:
        (repo / ".sparkle" / "tasks" / f"{slug}.md").write_text("# task\n", encoding="utf-8")
    subprocess.run(["git", "init", "-q"], cwd=repo, check=True)
    return repo


def _run_main(tmp_path, monkeypatch, events, repo, session_id="sess-1", raw_lines=None):
    """Run the hook's main() in-process from inside <repo>; return (stderr, logs)."""
    transcript = tmp_path / f"{session_id}.jsonl"
    lines = raw_lines if raw_lines is not None else [json.dumps(e) for e in events]
    transcript.write_text("\n".join(lines) + "\n", encoding="utf-8")
    monkeypatch.chdir(repo)
    monkeypatch.setattr(sys, "stdin", io.StringIO(json.dumps(
        {"session_id": session_id, "transcript_path": str(transcript)})))
    err = io.StringIO()
    monkeypatch.setattr(sys, "stderr", err)
    with pytest.raises(SystemExit):
        ctm.main()
    logs = sorted((repo / ".untracked" / "agent-logs" / "claude").glob("[0-9]*/*.md"))
    return err.getvalue(), logs


def _slugs_header(log_text):
    m = re.search(r"^\*\*Task Slugs\*\*: (.*)$", log_text, re.M)
    return re.findall(r"`([^`]+)`", m.group(1)) if m else []


def _command(name, args):
    return {"type": "user", "message": {"role": "user", "content":
            f"<command-message>sparkle:{name}</command-message>\n"
            f"<command-name>/sparkle:{name}</command-name>\n"
            f"<command-args>{args}</command-args>"}}


def _meta_prompt(text):
    return {"type": "user", "isMeta": True, "message": {"role": "user", "content": [
        {"type": "text", "text": text}]}}


def _assistant(text):
    return {"type": "assistant", "message": {"role": "assistant", "id": "m", "content": [
        {"type": "text", "text": text}]}}


# ---------------------------------------------------------------------------
# BUG-257  templates/claude_transcript_to_md.py TASK_SLUG_PATTERNS lines 24-31.
#
# The command-argument pattern is `/sparkle:(build|plan|task|creative|reflect|
# archive|verify|e2e|spike|brainstorm)\s+(<slug>)`. Two things stop it ever
# indexing a real slash command:
#   1. Claude Code records `/sparkle:verify my-slug` as
#      `<command-name>/sparkle:verify</command-name>\n<command-args>my-slug</command-args>`
#      -- after the command name comes `<`, never whitespace, so `\s+` fails.
#   2. The list is stale: spec, design, close, research and go are missing, and
#      plan, creative, archive, e2e and spike no longer exist.
# So a session's slug is found only if the model happens to write a
# `<type>/<slug>` branch or `.sparkle/tasks/<slug>.md` in prose. When it does not, the
# session never lands in by-task/<slug>/ and /sparkle:reflect falls back to a date
# scan, telling the user to "Run /sparkle:ignite to upgrade" (wrong advice).

@pytest.mark.parametrize("name,args", [
    ("spec", "login-form"), ("design", "login-form"), ("build", "login-form"),
    ("verify", "login-form"), ("close", "login-form"),
    ("task", '"Add a login form" --slug login-form'),
])
def test_a_slash_command_argument_indexes_the_session(tmp_path, monkeypatch, name, args):
    repo = _repo(tmp_path, ["login-form"])
    _, logs = _run_main(tmp_path, monkeypatch, [_command(name, args), _assistant("Done.")], repo)
    assert logs, "no log was written"
    assert "login-form" in _slugs_header(logs[0].read_text(encoding="utf-8")), (
        f"`/sparkle:{name} {args}` as Claude Code records it did not index the session under login-form")


def test_bug257_control_a_branch_name_in_prose_is_found(tmp_path, monkeypatch):
    repo = _repo(tmp_path, ["login-form"])
    _, logs = _run_main(tmp_path, monkeypatch,
                        [_assistant("Committed on `feat/login-form`.")], repo)
    assert "login-form" in _slugs_header(logs[0].read_text(encoding="utf-8"))


# ---------------------------------------------------------------------------
# BUG-258  templates/claude_transcript_to_md.py extract_task_slugs() lines 132-168.
#
# Every user/assistant text is scanned, including the `isMeta` event that carries
# the expanded slash command -- Sparkle's own commands/*.md. Run on a real
# /sparkle:task -> verify -> close transcript (2026-11-05, Claude Code 2.1.318) it
# returned ['fix-null-pointer-in-user-service', 'login-button',
# 'update-database-timeout', 'hello-world-greeting-arg', 'starts', 'e2e', 'for',
# 'when', 'or']: the command files' example slugs and the English word after a
# command name in prose ("Run /sparkle:build for remaining phases"). Only
# hello-world-greeting-arg was the task. Each becomes a `**Task Slugs**` entry and
# a by-task/<word>/ directory, so every session that ran /sparkle:build is filed
# under by-task/login-button/, by-task/for/ and the rest.

@pytest.mark.parametrize("junk,event", [
    ("fix-null-pointer-in-user-service",
     _meta_prompt("Example:\n→ Branch: fix/fix-null-pointer-in-user-service (off origin/main)\n")),
    ("for", _meta_prompt("-> Guidance: Run /sparkle:build for remaining phases\n")),
    ("when", _assistant("Next: run /sparkle:verify when all phases pass.")),
])
def test_example_slugs_and_prose_words_are_not_task_slugs(tmp_path, monkeypatch, junk, event):
    repo = _repo(tmp_path, ["login-form"])
    _, logs = _run_main(tmp_path, monkeypatch,
                        [event, _assistant("Committed on `feat/login-form`.")], repo)
    slugs = _slugs_header(logs[0].read_text(encoding="utf-8"))
    assert junk not in slugs, f"{junk!r} was indexed as a task slug: {slugs}"
    assert "login-form" in slugs


# ---------------------------------------------------------------------------
# BUG-259  templates/claude_transcript_to_md.py main() lines 519-529.
#
# by-task/<slug>/<file> is created with Path.symlink_to(). On Windows that needs
# Developer Mode or an elevated process; otherwise it raises
# `OSError: [WinError 1314] A required privilege is not held by the client`
# (reproduced on this machine, 2026-11-05). The exception escapes the slug loop to
# main()'s catch-all, which prints a traceback, so on a default Windows setup the
# by-task index /sparkle:reflect reads first is never written for any slug.
# Correct: fall back to something an unprivileged user can create (a hard link, a
# copy, or a pointer file), per slug. Green on Linux, where the defect is absent.

def test_the_by_task_index_is_written_on_every_platform(tmp_path, monkeypatch):
    repo = _repo(tmp_path, ["login-form"])
    _, logs = _run_main(tmp_path, monkeypatch,
                        [_assistant("Committed on `feat/login-form`.")], repo)
    assert logs
    entries = list((repo / ".untracked" / "agent-logs" / "claude" / "by-task" / "login-form").glob("*"))
    assert entries, "by-feat/login-form/ is empty -- /sparkle:reflect's primary source has nothing"
    text = entries[0].read_text(encoding="utf-8")
    assert text == logs[0].read_text(encoding="utf-8") or logs[0].name in text, (
        "the by-task entry neither is nor points at the session log")


# ---------------------------------------------------------------------------
# BUG-260  templates/claude_transcript_to_md.py group_into_turns() lines 326-332,
# generate_markdown() lines 454-461.
#
# Only file-history-snapshot, progress and system are skipped as non-conversational;
# every other event type is dumped whole, as indented JSON, into "Appendix: Unknown
# Events". Claude Code 2.1.318 writes eleven other non-conversational types
# (api-request, api-request-blob, session-owner, atis-latch, last-prompt, attachment,
# mode, tools-used, queue-operation, cost-state, api-request-shape). Measured on a
# real 2.15 MB transcript: the generated log was 1.50 MB, of which the appendix was
# 1.11 MB (74%), 261 events; an api-request-blob carries the whole request (system
# prompt, CLAUDE.md). The reflection agent reads these logs whole. Ruled fix: count
# each skipped type on one line instead of dumping it (TestGenerateMarkdown pins
# the count line); this case asserts the size.

def test_non_conversational_events_do_not_dominate_the_log(tmp_path):
    events = [{"type": "user", "message": {"role": "user", "content": "hello"}},
              _assistant("hi")]
    events += [{"type": "api-request-blob", "hash": str(i),
                "message": {"role": "user", "content": [{"type": "text", "text": "x" * 20000}]}}
               for i in range(20)]
    md = ctm.generate_markdown("s", Path("t.jsonl"), Path("."),
                               {"branch": "b", "commit": "c", "dirty": False}, events, [])
    assert len(md) < 100_000, (
        f"a two-turn session produced a {len(md):,}-character log: 20 api-request-blob "
        "events were dumped whole into the Unknown Events appendix")


# ---------------------------------------------------------------------------
# BUG-261  templates/claude_transcript_to_md.py parse_transcript() lines 240-242,
# extract_task_slugs() lines 142-148, group_into_turns() lines 268-274.
#
# The sibling of BUG-41 (fixed in claude_telemetry.py read_events()): a line that is
# valid JSON but not an object (`[]`, `null`) is appended as an event, and an event
# whose "message" is null reaches `message.get(...)`. Either raises AttributeError in
# extract_task_slugs(); main()'s catch-all exits 0, but no log is written at all --
# the whole session is lost for one odd line. Correct: skip non-object lines and
# non-object messages (or list them in the appendix) and still write the log.

@pytest.mark.parametrize("odd_line", ["[]", "null", json.dumps({"type": "user", "message": None})])
def test_one_odd_transcript_line_does_not_lose_the_log(tmp_path, monkeypatch, odd_line):
    repo = _repo(tmp_path)
    good = json.dumps({"type": "user", "message": {"role": "user", "content": "hello there"}})
    _, logs = _run_main(tmp_path, monkeypatch, None, repo, raw_lines=[odd_line, good])
    assert logs, f"the line {odd_line!r} lost the whole session log"
    assert "hello there" in logs[0].read_text(encoding="utf-8")


def test_bug261_control_a_clean_transcript_writes_its_log(tmp_path, monkeypatch):
    repo = _repo(tmp_path)
    good = json.dumps({"type": "user", "message": {"role": "user", "content": "hello there"}})
    _, logs = _run_main(tmp_path, monkeypatch, None, repo, raw_lines=[good])
    assert logs and "hello there" in logs[0].read_text(encoding="utf-8")


# ---------------------------------------------------------------------------
# BUG-263  templates/claude_transcript_to_md.py main() lines 513-517.
#
# The "atomic write" is `temp_path.rename(output_path)`. On Windows Path.rename
# raises FileExistsError when the target exists (os.replace is the portable
# replace). The file name is HHMM__<session_id>.md, and `claude --resume` keeps the
# session id (--fork-session exists to make a new one), so a session that is ended,
# resumed and ended again within the same minute fires SessionEnd twice for one
# name: the second, more complete log is lost and HHMM__<id>.tmp is left behind.
# Green on Linux, where rename replaces.

class _FixedClock(real_datetime):
    @classmethod
    def now(cls, tz=None):
        return real_datetime(2026, 11, 5, 14, 5, 0)


def test_a_second_session_end_in_the_same_minute_replaces_the_log(tmp_path, monkeypatch):
    repo = _repo(tmp_path)
    monkeypatch.setattr(ctm, "datetime", _FixedClock)
    first = json.dumps({"type": "user", "message": {"role": "user", "content": "first part"}})
    second = json.dumps({"type": "user", "message": {"role": "user", "content": "resumed part"}})
    _run_main(tmp_path, monkeypatch, None, repo, raw_lines=[first])
    _, logs = _run_main(tmp_path, monkeypatch, None, repo, raw_lines=[first, second])
    assert len(logs) == 1
    assert "resumed part" in logs[0].read_text(encoding="utf-8"), (
        "the second SessionEnd for the same session and minute did not replace the log")
    assert not list(logs[0].parent.glob("*.tmp")), "a .tmp file was left behind"


# ---------------------------------------------------------------------------
# BUG-264  templates/claude_transcript_to_md.py generate_markdown() lines 440, 448
# (and 197, 206, 220 in format_tool_result).
#
# A tool result is wrapped in a fixed three-backtick fence. A result that itself
# contains a fence -- any Read of a Markdown file with a code block, which in a
# Sparkle project is most of them -- closes the log's fence early: the rest of that
# result renders as Markdown, and the log's own closing ``` opens a new code block
# that swallows the following turns. Correct: fence with more backticks than the
# longest run inside (or with ~~~ when the text has no tildes), per CommonMark
# (https://spec.commonmark.org/0.31.2/#fenced-code-blocks).

def _code_lines(md):
    """Indexes of the lines CommonMark puts inside a fenced code block."""
    inside, fence, out = False, "", set()
    for i, line in enumerate(md.split("\n")):
        s = line.lstrip(" ")
        if len(line) - len(s) <= 3 and (m := re.match(r"(`{3,}|~{3,})(.*)$", s)):
            run, rest = m.group(1), m.group(2)
            if not inside and not (run[0] == "`" and "`" in rest):
                inside, fence = True, run
                continue
            if inside and run[0] == fence[0] and len(run) >= len(fence) and not rest.strip():
                inside = False
                continue
        if inside:
            out.add(i)
    return out


def test_a_tool_result_with_a_code_fence_stays_inside_its_block():
    result = "# Notes\n```bash\nls -la\n```\nAFTER-THE-INNER-FENCE"
    events = [
        {"type": "assistant", "message": {"role": "assistant", "content": [
            {"type": "tool_use", "id": "t1", "name": "Read", "input": {"file_path": "n.md"}}]}},
        {"type": "user", "message": {"role": "user", "content": [
            {"type": "tool_result", "tool_use_id": "t1", "content": result}]}},
        _assistant("NEXT-TURN-PROSE"),
    ]
    md = ctm.generate_markdown("s", Path("t.jsonl"), Path("."),
                               {"branch": "b", "commit": "c", "dirty": False}, events, [])
    lines, code = md.split("\n"), _code_lines(md)
    after = next(i for i, l in enumerate(lines) if "AFTER-THE-INNER-FENCE" in l)
    nxt = next(i for i, l in enumerate(lines) if "NEXT-TURN-PROSE" in l)
    assert after in code, "the tool result's last line escaped its code block"
    assert nxt not in code, "the next turn's prose was swallowed into a code block"


def test_bug264_control_a_plain_tool_result_is_one_block():
    events = [
        {"type": "assistant", "message": {"role": "assistant", "content": [
            {"type": "tool_use", "id": "t1", "name": "Bash", "input": {"command": "ls"}}]}},
        {"type": "user", "message": {"role": "user", "content": [
            {"type": "tool_result", "tool_use_id": "t1", "content": "a.txt\nPLAIN-LAST-LINE"}]}},
        _assistant("NEXT-TURN-PROSE"),
    ]
    md = ctm.generate_markdown("s", Path("t.jsonl"), Path("."),
                               {"branch": "b", "commit": "c", "dirty": False}, events, [])
    lines, code = md.split("\n"), _code_lines(md)
    assert next(i for i, l in enumerate(lines) if "PLAIN-LAST-LINE" in l) in code
    assert next(i for i, l in enumerate(lines) if "NEXT-TURN-PROSE" in l) not in code


# BUG-259, on every OS: Linux allows the symlink, so the case above never
# reaches the fallbacks there. Refuse the symlink (and then the hard link) the
# way Windows does, and the entry is still made.

def _refuse(*_a, **_k):
    raise OSError(1314, "A required privilege is not held by the client")


def test_bug259_a_refused_symlink_falls_back_to_a_hard_link(tmp_path, monkeypatch):
    log = tmp_path / "2026-11-05" / "1405__s.md"
    log.parent.mkdir()
    log.write_text("the log\n", encoding="utf-8")
    monkeypatch.setattr(Path, "symlink_to", _refuse)
    kind = ctm.link_into_task_dir(log, tmp_path / "by-task" / "login-form")
    entry = tmp_path / "by-task" / "login-form" / log.name
    assert kind == "hardlink"
    assert entry.read_text(encoding="utf-8") == "the log\n"


def test_bug259_with_no_link_at_all_a_pointer_file_names_the_log(tmp_path, monkeypatch):
    log = tmp_path / "2026-11-05" / "1405__s.md"
    log.parent.mkdir()
    log.write_text("the log\n", encoding="utf-8")
    monkeypatch.setattr(Path, "symlink_to", _refuse)
    monkeypatch.setattr(ctm.os, "link", _refuse)
    kind = ctm.link_into_task_dir(log, tmp_path / "by-task" / "login-form")
    entry = tmp_path / "by-task" / "login-form" / log.name
    assert kind == "pointer"
    assert entry.read_text(encoding="utf-8").strip() == "../../2026-11-05/1405__s.md"


def test_bug259_a_second_write_of_the_same_name_refreshes_a_hard_link(tmp_path, monkeypatch):
    log = tmp_path / "2026-11-05" / "1405__s.md"
    log.parent.mkdir()
    log.write_text("first\n", encoding="utf-8")
    monkeypatch.setattr(Path, "symlink_to", _refuse)
    task_dir = tmp_path / "by-task" / "login-form"
    ctm.link_into_task_dir(log, task_dir)
    tmp = log.with_suffix(".tmp")
    tmp.write_text("second\n", encoding="utf-8")
    ctm.os.replace(tmp, log)  # what main() does on a second SessionEnd
    ctm.link_into_task_dir(log, task_dir)
    assert (task_dir / log.name).read_text(encoding="utf-8") == "second\n"


# BUG-258 control: the repo filter keeps a task that lives only on its branch
# (no task file in this checkout), and drops a slug the project does not have.

def test_bug258_control_a_task_branch_alone_keeps_its_slug(tmp_path):
    repo = _repo(tmp_path)
    git = ["git", "-c", "user.email=t@t", "-c", "user.name=t"]
    (repo / "README.md").write_text("x\n", encoding="utf-8")
    subprocess.run(git + ["add", "-A"], cwd=repo, check=True, capture_output=True)
    subprocess.run(git + ["commit", "-qm", "base"], cwd=repo, check=True, capture_output=True)
    subprocess.run(["git", "branch", "fix/branch-only"], cwd=repo, check=True, capture_output=True)
    assert ctm.known_task_slugs(["branch-only", "not-a-task"], repo) == ["branch-only"]


def test_bug258_an_is_meta_event_is_not_scanned_for_slugs():
    # The repo filter in main() would drop this example slug too; this pins the
    # isMeta skip on its own.
    events = [_meta_prompt("→ Branch: feat/login-button (off origin/main)\n"),
              _assistant("Committed on `feat/login-form`.")]
    assert ctm.extract_task_slugs(events) == ["login-form"]
