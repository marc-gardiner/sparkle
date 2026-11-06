"""Bug-hunt repros, 2026-11-06 sweep, area D: templates/claude_transcript_to_md.py,
the SessionEnd log writer that /sparkle:reflect reads through
.untracked/agent-logs/claude/by-task/<slug>/.

Every case marked `@bughunt` asserts the CORRECT behaviour of a defect that is
still unfixed, so it FAILS today (BUG-259 and BUG-263 only on Windows, where the
defect lives). It is skipped unless SPARKLE_BUGHUNT=1:

    SPARKLE_BUGHUNT=1 python -m pytest tests/python/test_bughunt_d_transcript.py -q

The remediation document (.untracked/bug-hunt-2026-11-06-d.md, gitignored) has one
section per BUG id. As each bug is fixed, delete that case's `@bughunt` line so it
runs unconditionally (tests/README.md, "Bug-hunt cases").

Cases named `..._control` are NOT gated: they pin the neighbouring behaviour that
is correct today, so a fix that turns one red is too broad.

The transcript shapes below are copied from real Claude Code 2.1.318 transcripts
on this machine (2026-11-05): a slash command is a user message whose content is
`<command-message>…</command-message>\\n<command-name>/sparkle:x</command-name>\\n
<command-args>…</command-args>`, followed by a user event with `"isMeta": true`
whose text is the command file's own Markdown.
"""

import io
import json
import os
import re
import subprocess
import sys
from datetime import datetime as real_datetime
from pathlib import Path

import pytest

import claude_transcript_to_md as ctm

bughunt = pytest.mark.skipif(
    os.getenv("SPARKLE_BUGHUNT") != "1",
    reason="bug-hunt repro, area D (SPARKLE_BUGHUNT=1 to run)",
)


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
# `feature/<slug>` or `.sparkle/tasks/<slug>.md` in prose. When it does not, the
# session never lands in by-task/<slug>/ and /sparkle:reflect falls back to a date
# scan, telling the user to "Run /sparkle:ignite to upgrade" (wrong advice).

@bughunt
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
                        [_assistant("Committed on `task/login-form`.")], repo)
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
# a by-task/<word>/ directory, so every session that ran /sparkle:task is filed
# under by-task/login-button/, by-task/for/ and the rest.

@bughunt
@pytest.mark.parametrize("junk,event", [
    ("fix-null-pointer-in-user-service",
     _meta_prompt("Example:\n→ Branch: task/fix-null-pointer-in-user-service (off origin/main)\n")),
    ("for", _meta_prompt("-> Guidance: Run /sparkle:build for remaining phases\n")),
    ("when", _assistant("Next: run /sparkle:verify when all phases pass.")),
])
def test_example_slugs_and_prose_words_are_not_task_slugs(tmp_path, monkeypatch, junk, event):
    repo = _repo(tmp_path, ["login-form"])
    _, logs = _run_main(tmp_path, monkeypatch,
                        [event, _assistant("Committed on `task/login-form`.")], repo)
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

@bughunt
def test_the_by_task_index_is_written_on_every_platform(tmp_path, monkeypatch):
    repo = _repo(tmp_path, ["login-form"])
    _, logs = _run_main(tmp_path, monkeypatch,
                        [_assistant("Committed on `task/login-form`.")], repo)
    assert logs
    entries = list((repo / ".untracked" / "agent-logs" / "claude" / "by-task" / "login-form").glob("*"))
    assert entries, "by-task/login-form/ is empty -- /sparkle:reflect's primary source has nothing"
    text = entries[0].read_text(encoding="utf-8")
    assert text == logs[0].read_text(encoding="utf-8") or logs[0].name in text, (
        "the by-task entry neither is nor points at the session log")


# ---------------------------------------------------------------------------
# BUG-260 ⚑  templates/claude_transcript_to_md.py group_into_turns() lines 326-332,
# generate_markdown() lines 454-461.
#
# Only file-history-snapshot, progress and system are skipped as non-conversational;
# every other event type is dumped whole, as indented JSON, into "Appendix: Unknown
# Events". Claude Code 2.1.318 writes eleven other non-conversational types
# (api-request, api-request-blob, session-owner, atis-latch, last-prompt, attachment,
# mode, tools-used, queue-operation, cost-state, api-request-shape). Measured on a
# real 2.15 MB transcript: the generated log was 1.50 MB, of which the appendix was
# 1.11 MB (74%), 261 events; an api-request-blob carries the whole request (system
# prompt, CLAUDE.md). The reflection agent reads these logs whole. ⚑ Which fix (skip
# them, list a count per type, or trim each) is a ruling; this test asserts only
# what every option satisfies: bulky non-conversational events do not dominate.

@bughunt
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

@bughunt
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


@bughunt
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


@bughunt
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
