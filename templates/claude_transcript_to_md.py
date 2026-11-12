#!/usr/bin/env python3
"""
Convert Claude Code session transcript (JSONL) to deterministic Markdown log.

Reads hook event JSON from stdin, extracts transcript_path, and generates
a Markdown file in .untracked/agent-logs/claude/YYYY-MM-DD/HHmm__<session_id>.md
"""

import json
import re
import sys
import os
import subprocess
from datetime import datetime
from pathlib import Path
from typing import Dict, List, Any, Optional


SCHEMA_VERSION = 3  # v3: adds sibling claude_telemetry.py (token/turn/latency telemetry) run by the same SessionEnd wrapper
MAX_OUTPUT_LINES = 200  # Trim long outputs to first/last N lines
_SLUG = r'[a-z0-9][a-z0-9-]{0,59}'


def task_branch_types(taxonomy: Optional[Path] = None) -> List[str]:
    """The task-branch prefixes: the TYPE VALUES block of the SCOUT_TASK_FIELDS section in
    context/canonical-taxonomy.md. scripts/lib/task-branch.sh is the shell reader of the
    same block; tests/scripts/lib/task-branch.test.sh holds the two to one set. Empty when
    the file is missing: then no branch name names a slug, and the other patterns still do."""
    path = taxonomy or Path(__file__).resolve().parent.parent / "context" / "canonical-taxonomy.md"
    try:
        lines = path.read_text(encoding="utf-8").splitlines()
    except OSError:
        return []
    types: List[str] = []
    in_section = in_block = False
    for line in lines:
        if line.startswith("## "):
            if in_block:
                break
            in_section = "taxonomy://SCOUT_TASK_FIELDS" in line
            continue
        if not in_section:
            continue
        if in_block:
            if line.startswith("```"):
                break
            if line.split():
                types.append(line.split()[0])
        elif "TYPE VALUES (exact strings, case-sensitive):" in line:
            in_block = True
    return types


_TYPES = task_branch_types()
# The admin branches, never a task's (scripts/lib/task-branch.sh).
_ADMIN_SLUGS = {"sparkle-admin", "sparkle-init", "sparkle-learning"}
# Slugs only appear in unambiguous contexts — a bare kebab-case word is not a task
# reference. Each pattern captures the slug in group 1.
#
# Any `/sparkle:<command>`, not a list of names: a hard-coded list went stale
# (it named five commands that no longer exist and lacked spec, design, close,
# research and go). Prose like "run /sparkle:build for the rest" yields "for"
# here; main() keeps only slugs the project actually has (bug hunt 2026-11-06,
# BUG-257/258).
TASK_SLUG_PATTERNS = [
    re.compile(r'\.sparkle/tasks/(' + _SLUG + r')\.md'),
    re.compile(r'/sparkle:[a-z][a-z-]*\s+(' + _SLUG + r')\b'),
]
# A task branch, <type>/<slug>. Not when the file gave no types: an empty alternation
# would match every `/word`.
if _TYPES:
    TASK_SLUG_PATTERNS.insert(1,
        re.compile(r'\b(?:' + '|'.join(map(re.escape, _TYPES)) + r')/(' + _SLUG + r')\b'))
# How Claude Code records a typed slash command: the name and its arguments in
# their own tags, so `/sparkle:verify login-form` is
# `<command-name>/sparkle:verify</command-name>\n<command-args>login-form</command-args>`.
# After the name comes `<`, never whitespace, so the prose pattern above never
# matched a real command (bug hunt 2026-11-06, BUG-257).
COMMAND_ARGS_RE = re.compile(
    r'<command-name>/sparkle:[a-z][a-z-]*</command-name>\s*<command-args>(.*?)</command-args>',
    re.S,
)
_SLUG_FLAG_RE = re.compile(r'--slug(?:=|\s+)([\'"]?)(' + _SLUG + r')\1(?![a-z0-9-])')


def slug_from_command_args(args: str) -> Optional[str]:
    """The task slug a sparkle command's recorded arguments name: the value of
    `--slug`, else the first argument when it is a slug itself."""
    m = _SLUG_FLAG_RE.search(args)
    if m:
        return m.group(2)
    words = args.split()
    if words and re.fullmatch(_SLUG, words[0]):
        return words[0]
    return None


def get_repo_root() -> Path:
    """Get the git repository root directory."""
    try:
        result = subprocess.run(
            ["git", "rev-parse", "--show-toplevel"],
            capture_output=True,
            text=True,
            check=True
        )
        return Path(result.stdout.strip())
    except subprocess.CalledProcessError:
        # Fallback: use current directory
        return Path.cwd()


def get_git_metadata() -> Dict[str, Any]:
    """Extract git branch, commit SHA, and dirty status."""
    metadata = {
        "branch": "unknown",
        "commit": "unknown",
        "dirty": False
    }

    try:
        # Get current branch
        result = subprocess.run(
            ["git", "rev-parse", "--abbrev-ref", "HEAD"],
            capture_output=True,
            text=True,
            check=True
        )
        metadata["branch"] = result.stdout.strip()
    except subprocess.CalledProcessError:
        pass

    try:
        # Get commit SHA
        result = subprocess.run(
            ["git", "rev-parse", "HEAD"],
            capture_output=True,
            text=True,
            check=True
        )
        metadata["commit"] = result.stdout.strip()
    except subprocess.CalledProcessError:
        pass

    try:
        # Check if working tree is dirty
        result = subprocess.run(
            ["git", "status", "--porcelain"],
            capture_output=True,
            text=True,
            check=True
        )
        metadata["dirty"] = bool(result.stdout.strip())
    except subprocess.CalledProcessError:
        pass

    return metadata


def make_relative_to_home(path: Path) -> str:
    """Convert path to ~/ format if inside home directory.

    The tail is rendered with as_posix() so the result cannot come out with
    mixed separators. On Windows, interpolating the relative path directly
    produced `~/sub\\file.md` — a "~/" prefix, which is POSIX notation, glued
    to a backslash-separated tail. The whole point of this form is to be short
    and readable in a generated log, and half a separator convention is
    neither.
    """
    try:
        home = Path.home()
        if path.is_relative_to(home):
            return f"~/{path.relative_to(home).as_posix()}"
    except (ValueError, AttributeError):
        pass
    return str(path)


def trim_long_output(text: str, max_lines: int = MAX_OUTPUT_LINES) -> tuple[str, bool]:
    """Trim output to first/last N lines if too long. Returns (trimmed_text, was_trimmed)."""
    lines = text.splitlines()
    if len(lines) <= max_lines * 2:
        return text, False

    first_part = lines[:max_lines]
    last_part = lines[-max_lines:]
    trimmed_count = len(lines) - (max_lines * 2)

    trimmed = "\n".join(first_part)
    trimmed += f"\n\n... [{trimmed_count} lines omitted] ...\n\n"
    trimmed += "\n".join(last_part)

    return trimmed, True


def extract_task_slugs(events: List[Dict[str, Any]]) -> List[str]:
    """Extract task slugs from transcript events.

    Scans user and assistant message text for slugs in unambiguous contexts — a
    task-file path, a task branch name, or a sparkle command argument.
    Returns deduplicated list preserving first-occurrence order.
    """
    seen = set()
    task_slugs = []

    def add(slug: str) -> None:
        if slug not in seen:
            seen.add(slug)
            task_slugs.append(slug)

    for event in events:
        if not isinstance(event, dict):
            continue
        event_type = event.get("type", "")
        if event_type not in ("user", "assistant"):
            continue
        # An isMeta event carries the expanded slash command, i.e. Sparkle's
        # own commands/*.md: its example slugs ("→ Branch: fix/login-button")
        # filed every /sparkle:build session under by-task/login-button/ (bug
        # hunt 2026-11-06, BUG-258).
        if event.get("isMeta"):
            continue

        # A null or non-object message used to raise AttributeError here and
        # lose the whole log (bug hunt 2026-11-06, BUG-261).
        message = event.get("message")
        if not isinstance(message, dict):
            message = {}
        content = message.get("content", "")

        # Collect all text from the message
        texts = []
        if isinstance(content, str):
            texts.append(content)
        elif isinstance(content, list):
            for item in content:
                if isinstance(item, dict) and item.get("type") == "text":
                    texts.append(item.get("text", ""))

        # Search for task slugs in collected text
        for text in texts:
            if not isinstance(text, str):
                continue
            for m in COMMAND_ARGS_RE.finditer(text):
                slug = slug_from_command_args(m.group(1))
                if slug:
                    add(slug)
            for pattern in TASK_SLUG_PATTERNS:
                for m in pattern.finditer(text):
                    add(m.group(1))

    return task_slugs


def _git_ok(repo_root: Path, *args: str) -> bool:
    try:
        return subprocess.run(
            ["git", *args], cwd=repo_root, capture_output=True, text=True
        ).returncode == 0
    except OSError:
        return False


def _metadata_branch(repo_root: Path) -> Optional[str]:
    try:
        text = (repo_root / ".sparkle" / "sparkle-config.md").read_text(encoding="utf-8")
    except OSError:
        return None
    m = re.search(r'^\s*metadata_branch:\s*["\']?([A-Za-z0-9][A-Za-z0-9._/-]*)', text, re.M)
    return m.group(1) if m else None


def known_task_slugs(slugs: List[str], repo_root: Path) -> List[str]:
    """Keep only slugs that name a task this project has: a
    .sparkle/tasks/<slug>.md in the working tree or on the metadata branch, or
    a <type>/<slug> task branch, local or fetched. A word that only
    followed a command name in prose ("/sparkle:build for ...") or an example
    in a command file names none, and became a by-task/<word>/ directory
    (bug hunt 2026-11-06, BUG-258)."""
    metadata = _metadata_branch(repo_root)
    kept = []
    for slug in slugs:
        if not re.fullmatch(_SLUG, slug) or slug in _ADMIN_SLUGS:
            continue
        task_file = f".sparkle/tasks/{slug}.md"
        refs = [f"refs/{kind}/{prefix}/{slug}"
                for kind in ("heads", "remotes/origin") for prefix in _TYPES]
        found = (repo_root / task_file).is_file() or any(
            _git_ok(repo_root, "rev-parse", "--verify", "--quiet", ref) for ref in refs)
        if not found and metadata:
            found = any(_git_ok(repo_root, "cat-file", "-e", f"{ref}:{task_file}")
                        for ref in (metadata, f"origin/{metadata}"))
        if found:
            kept.append(slug)
    return kept


def fence(text: str) -> str:
    """A backtick fence one longer than the longest backtick run in text
    (at least three). A fixed ``` was closed early by any result holding its
    own fence, a Read of a Markdown file with a code block, and the log's own
    closing fence then swallowed the turns after it (bug hunt 2026-11-06,
    BUG-264; https://spec.commonmark.org/0.31.2/#fenced-code-blocks)."""
    longest = max((len(run) for run in re.findall(r"`+", text)), default=0)
    return "`" * max(3, longest + 1)


def format_tool_call(tool_call: Dict[str, Any]) -> str:
    """Format a tool call as JSON."""
    return f"```json\n{json.dumps(tool_call, indent=2, sort_keys=True)}\n```"


def format_tool_result(tool_result: Dict[str, Any]) -> str:
    """Format tool result with summary and optional full output."""
    output = []

    # Extract key fields
    tool_name = tool_result.get("name", "unknown")
    result_data = tool_result.get("result", {})

    output.append(f"**Tool**: `{tool_name}`\n")

    # Handle different result formats
    if isinstance(result_data, dict):
        # Check for common fields
        if "exit_code" in result_data:
            output.append(f"**Exit Code**: {result_data['exit_code']}")

        if "stdout" in result_data:
            stdout = result_data["stdout"]
            if stdout:
                trimmed, was_trimmed = trim_long_output(stdout)
                output.append("\n**Stdout**:")
                f = fence(trimmed)
                output.append(f"{f}\n{trimmed}\n{f}")
                if was_trimmed:
                    output.append("*(Output trimmed)*")

        if "stderr" in result_data:
            stderr = result_data["stderr"]
            if stderr:
                trimmed, was_trimmed = trim_long_output(stderr)
                output.append("\n**Stderr**:")
                f = fence(trimmed)
                output.append(f"{f}\n{trimmed}\n{f}")
                if was_trimmed:
                    output.append("*(Output trimmed)*")

        # Every other field. This used to render only when none of the three
        # known fields was present, so a result with exit_code plus
        # interrupted/duration_ms silently lost the extras (BUG-53, Phase 85).
        known = ("stdout", "stderr", "exit_code")
        extra = {k: v for k, v in result_data.items() if k not in known}
        has_known = len(extra) < len(result_data)
        if extra or not has_known:
            output.append("\n**Other fields**:" if has_known else "\n**Result**:")
            result_str = json.dumps(extra, indent=2, sort_keys=True)
            trimmed, was_trimmed = trim_long_output(result_str)
            f = fence(trimmed)
            output.append(f"{f}json\n{trimmed}\n{f}")
            if was_trimmed:
                output.append("*(Output trimmed)*")
    else:
        # Plain string or other type
        output.append(f"\n**Result**: {result_data}")

    return "\n".join(output)


def parse_transcript(transcript_path: Path) -> List[Dict[str, Any]]:
    """Parse JSONL transcript file into list of events."""
    events = []

    try:
        with open(transcript_path, 'r', encoding='utf-8') as f:
            for line_num, line in enumerate(f, 1):
                line = line.strip()
                if not line:
                    continue
                try:
                    event = json.loads(line)
                    # A line that is valid JSON but not an object (`[]`,
                    # `null`) used to be appended as an event, reach `.get`
                    # and lose the whole log (bug hunt 2026-11-06, BUG-261;
                    # the sibling of BUG-41 in claude_telemetry.py).
                    if not isinstance(event, dict):
                        events.append({
                            "type": "parse_error",
                            "line_number": line_num,
                            "error": f"not a JSON object: {type(event).__name__}",
                            "raw_line": line[:200],
                        })
                        continue
                    events.append(event)
                except json.JSONDecodeError as e:
                    # Include parse errors in output
                    events.append({
                        "type": "parse_error",
                        "line_number": line_num,
                        "error": str(e),
                        "raw_line": line
                    })
    except Exception as e:
        # If file can't be read, return error event
        return [{
            "type": "file_error",
            "error": str(e),
            "path": str(transcript_path)
        }]

    return events


def group_into_turns(events: List[Dict[str, Any]]) -> tuple[List[Dict[str, Any]], List[Dict[str, Any]]]:
    """Group events into conversational turns."""
    turns = []
    current_turn = None
    unknown_events = []

    for event in events:
        event_type = event.get("type", "unknown")

        # Handle user and assistant message events
        if event_type in ("user", "assistant"):
            message = event.get("message")
            if not isinstance(message, dict):
                message = {}  # null message: unknown, below (BUG-261)
            message_role = message.get("role")

            # Skip if no valid message
            if not message or message_role not in ("user", "assistant"):
                unknown_events.append(event)
                continue

            message_content = message.get("content", "")

            # Check if this is a tool result message (user messages with tool_result content)
            if event_type == "user" and isinstance(message_content, list):
                has_tool_result = any(
                    isinstance(item, dict) and item.get("type") == "tool_result"
                    for item in message_content
                )

                # Add tool results to current turn if it exists
                if has_tool_result and current_turn:
                    current_turn["tool_results"].append(event)
                    continue

            # Check if this is an assistant message with tool calls
            tool_calls = []
            text_parts = []
            thinking_parts = []

            if isinstance(message_content, list):
                for item in message_content:
                    if isinstance(item, dict):
                        if item.get("type") == "tool_use":
                            tool_calls.append(item)
                        elif item.get("type") == "text":
                            text_parts.append(item.get("text", ""))
                        elif item.get("type") == "thinking":
                            thinking_parts.append(item.get("thinking", ""))
            elif isinstance(message_content, str):
                text_parts.append(message_content)

            # Start new turn for assistant or user messages
            if current_turn:
                turns.append(current_turn)

            current_turn = {
                "role": message_role,
                "text": "\n\n".join(text_parts) if text_parts else "",
                "thinking": "\n\n".join(thinking_parts) if thinking_parts else "",
                "tool_calls": tool_calls,
                "tool_results": [],
                "timestamp": event.get("timestamp", ""),
                "message_id": message.get("id", "")
            }

        elif event_type in ("file-history-snapshot", "progress", "system"):
            # Known non-conversational events - skip silently
            continue

        else:
            # Unknown event type
            unknown_events.append(event)

    # Add final turn
    if current_turn:
        turns.append(current_turn)

    return turns, unknown_events


def generate_markdown(
    session_id: str,
    transcript_path: Path,
    repo_root: Path,
    git_metadata: Dict[str, Any],
    events: List[Dict[str, Any]],
    task_slugs: Optional[List[str]] = None,
) -> str:
    """Generate deterministic Markdown from parsed events."""
    output = []

    # Header
    output.append("# Claude Code Session Log\n")
    output.append(f"**Schema Version**: {SCHEMA_VERSION}\n")
    output.append(f"**Session ID**: `{session_id}`\n")
    output.append(f"**Generated At**: {datetime.now().isoformat()}\n")
    if task_slugs:
        output.append(f"**Task Slugs**: {', '.join(f'`{slug}`' for slug in task_slugs)}\n")
    output.append(f"**Repository Root**: `{repo_root}`\n")
    output.append(f"**Git Branch**: `{git_metadata['branch']}`\n")
    output.append(f"**Git Commit**: `{git_metadata['commit']}`\n")
    output.append(f"**Working Tree Dirty**: {git_metadata['dirty']}\n")
    output.append(f"**Transcript Path**: `{make_relative_to_home(transcript_path)}`\n")
    output.append("\n---\n")

    # Group events into turns
    turns, unknown_events = group_into_turns(events)

    # Render turns
    for turn_num, turn in enumerate(turns, 1):
        output.append(f"\n## Turn {turn_num}\n")

        # User or Assistant section
        role = turn["role"].title()
        output.append(f"\n### {role}\n")

        # Timestamp if available
        if turn.get("timestamp"):
            output.append(f"*{turn['timestamp']}*\n\n")

        # Thinking (for assistant messages)
        if turn.get("thinking"):
            output.append("<details>\n<summary>Thinking</summary>\n\n")
            output.append(turn["thinking"])
            output.append("\n</details>\n\n")

        # Main text content
        if turn.get("text"):
            output.append(turn["text"])
            output.append("\n\n")

        # Tool calls
        if turn["tool_calls"]:
            output.append("\n#### Tool Calls\n")
            for i, tool_call in enumerate(turn["tool_calls"], 1):
                tool_name = tool_call.get("name", "unknown")
                tool_input = tool_call.get("input", {})
                output.append(f"\n**{i}. {tool_name}**\n")
                output.append(f"```json\n{json.dumps(tool_input, indent=2, sort_keys=True)}\n```\n")

        # Tool results
        if turn["tool_results"]:
            output.append("\n#### Tool Results\n")
            for i, result_event in enumerate(turn["tool_results"], 1):
                message = result_event.get("message", {})
                content = message.get("content", [])

                for item in content if isinstance(content, list) else []:
                    if isinstance(item, dict) and item.get("type") == "tool_result":
                        tool_use_id = item.get("tool_use_id", "unknown")
                        result_content = item.get("content", "")
                        is_error = item.get("is_error", False)

                        output.append(f"\n**{i}. Result for {tool_use_id}**")
                        if is_error:
                            output.append(" (Error)")
                        output.append("\n\n")

                        # A tool_result's content is a string OR a list of
                        # content blocks ([{"type": "text", "text": ...}], the
                        # Messages API's own shape). The list form used to go
                        # straight to json.dumps: the text collapsed onto ONE
                        # line of escaped "\n"s, so MAX_OUTPUT_LINES never saw
                        # a single line break and a 10,000-line result was
                        # written out whole, unreadable (bug hunt 2026-09-27,
                        # BUG-80). Text blocks are rendered as the text they
                        # are; anything else (an image block) stays JSON.
                        if isinstance(result_content, list):
                            texts = [
                                b.get("text", "") for b in result_content
                                if isinstance(b, dict) and b.get("type") == "text"
                            ]
                            others = [
                                b for b in result_content
                                if not (isinstance(b, dict) and b.get("type") == "text")
                            ]
                            if texts:
                                result_content_text = "\n".join(texts)
                                trimmed, was_trimmed = trim_long_output(result_content_text)
                                f = fence(trimmed)
                                output.append(f"{f}\n{trimmed}\n{f}\n")
                                if was_trimmed:
                                    output.append("*(Output trimmed)*\n")
                            if others:
                                output.append(f"```json\n{json.dumps(others, indent=2, sort_keys=True)}\n```\n")
                        elif isinstance(result_content, str):
                            if result_content:
                                trimmed, was_trimmed = trim_long_output(result_content)
                                f = fence(trimmed)
                                output.append(f"{f}\n{trimmed}\n{f}\n")
                                if was_trimmed:
                                    output.append("*(Output trimmed)*\n")
                        else:
                            output.append(f"```json\n{json.dumps(result_content, indent=2, sort_keys=True)}\n```\n")

    # Every event that is not a conversational turn is counted by type, not
    # dumped. Claude Code writes many such types (api-request-blob carries the
    # whole request: system prompt, CLAUDE.md), and dumping them whole made a
    # real log 74% appendix, which the reflection agent reads in full. A list
    # of types to skip would go stale as new ones appear; a count cannot (bug
    # hunt 2026-11-06, BUG-260). This script's own parse_error and file_error
    # records are the exception: they are small and say what went wrong.
    errors = []
    counts: Dict[str, int] = {}
    for event in unknown_events:
        etype = event.get("type") if isinstance(event, dict) else None
        if etype in ("parse_error", "file_error"):
            errors.append(event)
            continue
        if etype in ("user", "assistant"):
            etype = f"{etype} (no valid message)"
        label = etype if isinstance(etype, str) and etype else "(no type)"
        counts[label] = counts.get(label, 0) + 1
    if counts:
        output.append("\n---\n")
        output.append("\n## Appendix: Skipped Events\n")
        output.append("\nEvents that are not conversation turns, counted by type and left out:\n\n")
        for label in sorted(counts):
            output.append(f"- `{label}`: {counts[label]}\n")
    if errors:
        output.append("\n---\n")
        output.append("\n## Appendix: Transcript Errors\n")
        for i, event in enumerate(errors, 1):
            output.append(f"\n### Error {i}\n")
            output.append(f"```json\n{json.dumps(event, indent=2, sort_keys=True)}\n```\n")

    return "".join(output)


def link_into_task_dir(log_path: Path, task_dir: Path) -> str:
    """Put an entry for log_path in task_dir, named as the log. A relative
    symlink (by-task/<slug>/file.md -> ../../2026-02-21/file.md) where the OS
    allows one; else a hard link; else a one-line pointer file holding that
    relative path. Windows refuses a symlink without Developer Mode or
    elevation (WinError 1314), and the exception used to leave by-task/
    empty for every slug (bug hunt 2026-11-06, BUG-259). Returns which kind
    was made: "symlink", "hardlink" or "pointer"."""
    task_dir.mkdir(parents=True, exist_ok=True)
    entry = task_dir / log_path.name
    # Made fresh each time: a hard link or pointer left from an earlier write
    # of the same name would still show the older log.
    if entry.is_symlink() or entry.exists():
        entry.unlink()
    relative_target = os.path.relpath(log_path, task_dir)
    try:
        entry.symlink_to(relative_target)
        return "symlink"
    except OSError:
        pass
    try:
        os.link(log_path, entry)
        return "hardlink"
    except OSError:
        pass
    entry.write_text(Path(relative_target).as_posix() + "\n", encoding="utf-8")
    return "pointer"


def main():
    """Main entry point: read hook JSON from stdin and generate Markdown log."""
    try:
        # Read hook event from stdin
        hook_data = json.load(sys.stdin)

        # Extract required fields
        session_id = hook_data.get("session_id", "unknown")
        transcript_path = hook_data.get("transcript_path")

        if not transcript_path:
            print("ERROR: No transcript_path in hook data", file=sys.stderr)
            sys.exit(1)

        transcript_path = Path(transcript_path)

        # Get repository and git metadata
        repo_root = get_repo_root()
        git_metadata = get_git_metadata()

        # Parse transcript
        events = parse_transcript(transcript_path)

        # Extract task slugs from transcript content, keeping only the ones
        # this project actually has a task for (BUG-258)
        task_slugs = known_task_slugs(extract_task_slugs(events), repo_root)

        # Generate Markdown
        markdown = generate_markdown(
            session_id=session_id,
            transcript_path=transcript_path,
            repo_root=repo_root,
            git_metadata=git_metadata,
            events=events,
            task_slugs=task_slugs,
        )

        # Determine output path
        now = datetime.now()
        date_dir = now.strftime("%Y-%m-%d")
        time_prefix = now.strftime("%H%M")
        filename = f"{time_prefix}__{session_id}.md"

        output_dir = repo_root / ".untracked" / "agent-logs" / "claude" / date_dir
        output_dir.mkdir(parents=True, exist_ok=True)

        output_path = output_dir / filename

        # Atomic write: write to temp file, then replace. os.replace, not
        # Path.rename: on Windows rename refuses an existing target, so a
        # session ended, resumed and ended again in the same minute (same
        # HHMM__<session_id>.md) lost its newer log and left the .tmp behind
        # (bug hunt 2026-11-06, BUG-263).
        temp_path = output_path.with_suffix(".tmp")
        with open(temp_path, 'w', encoding='utf-8') as f:
            f.write(markdown)
        os.replace(temp_path, output_path)

        # Index the log under by-task/<slug>/ for each task slug
        if task_slugs:
            by_task_base = repo_root / ".untracked" / "agent-logs" / "claude" / "by-task"
            for slug in task_slugs:
                try:
                    link_into_task_dir(output_path, by_task_base / slug)
                except OSError as e:
                    print(f"WARNING: by-task/{slug}/ not indexed: {e}", file=sys.stderr)

        task_label = f" [{', '.join(task_slugs)}]" if task_slugs else ""
        print(f"Generated log{task_label}: {make_relative_to_home(output_path)}", file=sys.stderr)
        sys.exit(0)

    except Exception as e:
        print(f"ERROR: {e}", file=sys.stderr)
        import traceback
        traceback.print_exc(file=sys.stderr)
        sys.exit(0)  # Exit 0 to not break hook chain


if __name__ == "__main__":
    main()
