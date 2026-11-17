#!/usr/bin/env python3
"""Drive a real, non-interactive Claude Code session through a Sparkle task
lifecycle against a disposable SUT (ROADMAP.md Phase 14).

Reuses `claude -p`/`--session-id`/`--resume`/`--model` (confirmed present via
`claude --help` and https://code.claude.com/docs/en/cli-reference) rather
than the tmux/capture-pane pattern `docs/automation-notes.md` describes for
TUI automation — headless mode gives structured JSON per turn and avoids the
ghost-text failure mode that pattern exists to work around.

**Subscription auth only — the Anthropic API is not, and will not be, a
supported path.** Confirmed via `claude --help`: only `--bare` mode
restricts auth to `ANTHROPIC_API_KEY`/`apiKeyHelper` ("OAuth and keychain
are never read") — plain `-p` reads the same OAuth session an interactive
`claude` login uses. This module never passes `--bare`, never passes
`--max-budget-usd` (an API-billing-specific flag), and unconditionally
refuses to run if `ANTHROPIC_API_KEY` or `ANTHROPIC_AUTH_TOKEN` is present
in the environment — see `_check_subscription_auth()`. No override flag,
same no-override spirit as `scripts/commit-guard.sh`; if you need this to
run, unset the var. A run against a real subscription counts against its
usage/rate-limit window (the same 5-hour/weekly limits an interactive
session shares), not a metered dollar amount; `metrics.py`'s `$` figures are
a modeled comparison unit computed from token counts against published
rates, not a real invoice line — see `benchmark/README.md`.

Two consumers share this module: `benchmark/metrics.py`/`compare.py` (cost
comparison) and `benchmark/smoke.py` (mechanical pass/fail check, no cost
analysis). Both call `run_lifecycle()`.

Schema note: the exact JSON shape of `claude -p --output-format json`'s
result object is not formally documented here (matching the defensive-parse
convention `templates/claude_telemetry.py` already uses for the transcript
schema). Every field is read with `.get(...)` and a fallback; confirm the
real keys against a live run and tighten `_parse_result` if they differ.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import stat
import subprocess
import sys
import uuid
from dataclasses import dataclass, field
from datetime import datetime, timezone
from pathlib import Path
from typing import Optional

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_FIXTURE = REPO_ROOT / "benchmark" / "fixtures" / "hello-world"

# Env vars that make `claude` bill a metered API key instead of the ambient
# OAuth subscription session. Presence of any of these halts the run —
# unconditionally, no opt-in. The Anthropic API is not a supported path here.
API_KEY_ENV_VARS = ["ANTHROPIC_API_KEY", "ANTHROPIC_AUTH_TOKEN"]

# A subscription usage/rate limit hit mid-run is reported distinctly from a
# generic error so it isn't confused with a Sparkle-side bug.
#
# **The condition is not available structurally in this output mode.** The
# documented `--output-format json` result subtypes are `success`,
# `error_max_turns`, `error_max_budget_usd`, `error_during_execution` and
# `error_max_structured_output_retries`
# (https://code.claude.com/docs/en/agent-sdk/agent-loop, "Handle the
# result"); a rate limit arrives as `error_during_execution`, which that
# table defines as "an error interrupted the loop (for example, an API
# failure or cancelled request)" — indistinguishable from any other API
# failure. The one place the CLI reports it as its own category is the
# `system/api_retry` event's `error: "rate_limit"` value, and that event
# only exists under `--output-format stream-json`
# (https://code.claude.com/docs/en/headless, "Handle API retries"). This
# harness reads `json`, so keying on a subtype would mean inventing one.
#
# So the check stays textual, with two things the bare-substring version
# lacked (BUG-26):
#
# 1. **It only looks at a turn that actually failed.** A phase that came
#    back `is_error: false` cannot be a rate limit whatever its prose says,
#    and `RunConfig.feature_brief` is caller-supplied — "Implemented the
#    rate limit middleware; all tests pass" is an ordinary fixture result,
#    not a limit report.
# 2. **The phrasing is anchored to a limit being REPORTED** — a limit noun
#    next to a reached/exceeded/hit verb — rather than to the words
#    appearing anywhere in the text.
RATE_LIMIT_PATTERNS = [
    # "Claude usage limit reached", "API Error: Rate limit reached",
    # "rate limit exceeded"
    r"\b(?:rate|usage|quota|token|message|spend)\s+limits?\s+(?:reached|exceeded|hit)\b",
    r"\bquota\s+exceeded\b",
    # "You've hit your session limit · resets 3:45pm", "hit your weekly limit",
    # "You've hit your 5-hour limit · resets 9:30pm". `[\w-]`, not `\w`: a
    # hyphenated word like "5-hour" is Claude Code's current wording
    # (bug hunt 2026-11-06, BUG-253).
    r"\bhit\s+(?:your|the)\s+(?:[\w-]+\s+){0,2}limits?\b",
    # "reached your usage limit", "exceeded your specified API usage limits"
    r"\b(?:reached|exceeded)\s+(?:your|the)\s+(?:[\w-]+\s+){0,3}limits?\b",
    # "Your limit will reset at ..."
    r"\blimits?\s+will\s+reset\b",
]
_RATE_LIMIT_RE = re.compile("|".join(RATE_LIMIT_PATTERNS), re.IGNORECASE)

# Status markers surfaced in a command's final result text. Matched
# case-SENSITIVELY and anchored to a line, by `_find_status_marker` — see
# its docstring for why each of those two words is load-bearing.
#
# Only the structured protocol tokens a command's own vocabulary echoes
# back verbatim belong here (DECISION_NEEDED / ESCALATION, and HALT below)
# -- confirmed live these appear reliably. "TASK SLUG:" was removed after the first real
# run's final summary never contained it (that string was an internal step
# label, not something the model's reply is guaranteed to echo) -- build-phase
# success is judged by `is_error` alone instead, not a marker match. "HALT" (not "HALTED") is
# commands/close.md's actual vocabulary word for the PR-gate stop
# (`commands/close.md` § The PR); an upper-case tense suffix is allowed
# (HALT/HALTED) so the model's exact tense doesn't have to be predicted.
# It used to be matched case-INsensitively, which also swept up every
# lower-case "halt"/"escalation" in ordinary prose — see BUG-24.
#
# `BUILD_COMPLETE` is not here: no command prints it any more, and no
# recorded phase ever matched it.
STATUS_MARKERS = [
    "DECISION_NEEDED",
    "HALT",
    "ESCALATION",
]

# Markdown decoration a status line may open with, before the marker itself:
# a bullet, a blockquote, a heading, bold/emphasis asterisks.
_LINE_DECORATION = re.compile(r"[\s>#*+\-•]*")

# What a status line may trail off with, after the marker: whitespace, closing
# emphasis, sentence punctuation.
_TRAILING_PUNCTUATION = re.compile(r"[\s.!*:;,)\]\-—]*")

# A marker named in order to DENY it is a mention, not a status.
#
# `_DENIAL_AFTER` deliberately does not skip a colon: after a colon the marker
# is a LABEL and what follows is its message, so "ESCALATION: could not
# proceed" is a real escalation, while "ESCALATION was never reached" —
# marker as the subject of a negated verb — is not a completion.
_DENIAL_AFTER = re.compile(
    r"^\s+(?:(?:was|were|is|are|has|have|had|did|does|do|will|would|could|can|should)"
    r"\s+(?:not|never)\b|\w+n['’]t\b)",
    re.IGNORECASE,
)
_DENIAL_BEFORE = re.compile(
    r"\b(?:not|never|without|failed\s+to|unable\s+to)\s+(?:\w+\s+){0,3}$",
    re.IGNORECASE,
)


def _marker_pattern(marker: str) -> str:
    """Case-SENSITIVE match on the protocol token, allowing an upper-case
    tense suffix (HALT -> HALTED) but not a longer surrounding token."""
    return rf"(?<![A-Z0-9_]){re.escape(marker)}[A-Z]*(?![A-Z0-9_])"


WORKTREE_ROOT_PLACEHOLDER = "{{WORKTREE_ROOT}}"


def _default_permission_mode() -> str:
    """Root-aware default, so a normal (non-root) local run gets the
    simpler, fully deterministic mode instead of being forced onto the
    classifier-driven one that exists only to work around a root-specific
    restriction.

    `claude --permission-mode bypassPermissions` / `--dangerously-skip-
    permissions` is refused outright when running as root/sudo ("cannot be
    used with root/sudo privileges for security reasons") — confirmed live
    in this sandbox, which runs as root. Most local dev machines don't run
    as root, so `bypassPermissions` should just work there — untested,
    since every live run so far has been in this (root) sandbox; that gap
    is exactly why this function exists rather than hardcoding one mode for
    every environment. Falls back to "auto" (this harness's own host
    session's mode, confirmed live to run Bash unattended without the root
    restriction) only when actually running as root, or on a platform
    without `os.geteuid` (Windows) where root-ness can't be checked at all.
    """
    if not hasattr(os, "geteuid"):
        return "bypassPermissions"
    return "auto" if os.geteuid() == 0 else "bypassPermissions"


class HarnessHalt(RuntimeError):
    """Raised when a run hits a point it cannot proceed past unattended."""


# A run label names one directory directly under the scratch root, and that
# directory is rmtree'd by stage() and teardown(). Nothing used to check it:
# `--label .` (or "label": "" in a config) made the run dir the scratch root, so
# stage() deleted every other kept run; `..` deleted the scratch root's parent,
# benchmark/ itself; an absolute label deleted whatever it named (bug hunt
# 2026-11-06, BUG-252).
_LABEL_RE = re.compile(r"[A-Za-z0-9._-]+")


def safe_run_dir(scratch_root: Path, label: str) -> Path:
    """<scratch_root>/<label>, or HarnessHalt if that is not a directory
    strictly inside scratch_root: the label must be one plain path component
    (letters, digits, `.`, `_`, `-`), and not `.` or `..`."""
    if not isinstance(label, str) or not _LABEL_RE.fullmatch(label) or label in (".", ".."):
        raise HarnessHalt(
            f"run label {label!r} is not one plain path component "
            "(letters, digits, '.', '_', '-'; not '.' or '..') — refusing to delete anything")
    root = Path(scratch_root)
    run_dir = root / label
    if run_dir.resolve().parent != root.resolve():
        raise HarnessHalt(f"run dir {run_dir} is not directly inside {root} — refusing to delete anything")
    return run_dir


@dataclass
class RunConfig:
    label: str
    fixture_dir: Path = DEFAULT_FIXTURE
    scratch_root: Path = REPO_ROOT / "benchmark" / ".runs"
    plugin_dir: Path = REPO_ROOT
    settings_file: Optional[Path] = None
    model: Optional[str] = None
    # See _default_permission_mode(): "bypassPermissions" is refused
    # outright under root ("cannot be used with root/sudo privileges for
    # security reasons"), so this only falls back to the classifier-driven
    # "auto" mode when actually running as root (or on Windows, where
    # root-ness can't be checked). "acceptEdits" was tried and rejected —
    # it only auto-approves file edits, not Bash, so /sparkle:build's `git
    # checkout -b` stalled waiting for an approval no one could give in a
    # headless session (confirmed live: 27 turns narrating the block, no
    # error, no halt marker, nothing actually created).
    permission_mode: str = field(default_factory=_default_permission_mode)
    slug: str = "hello-world-greeting-arg"
    feature_brief: str = "Add an optional --shout flag to hello.py that uppercases the greeting"
    # Command sequence as (command, args-template) pairs. `{slug}` and
    # `{brief}` are substituted.
    #
    # The fixture ships Scout's approved graph (`.sparkle/roadmap/hello-world-greeting.md`):
    # one task that keeps every step, `spec` included, and whose description asks for two
    # phases. So the run starts at `/sparkle:spec <slug>`, which writes the task's
    # specification and its two-phase plan on `feat/<slug>`; `/sparkle:build <slug>` builds
    # one phase per run in a worktree and stops at its phase gate, so it runs twice, and the
    # declared resolution approves each phase. (A request typed to
    # `/sparkle:build "<request>"` is Scout's own path, and a task Scout sizes to drop `spec`
    # skips both of those; this default no longer drives it.)
    #
    # `verify` before `close`: /sparkle:close requires the capture, which
    # /sparkle:verify writes as its last step, to exist first (its phase gate,
    # context/phase-gates.md § Phase Gate: /sparkle:close, ROADMAP.md Phase 101).
    # Before that phase the stand-in was `reflect`; baselines recorded with it
    # are not comparable to a run of this sequence.
    #
    # `close` was `ship` until ROADMAP.md Phase 101 renamed the command to match
    # its stage, and `archive` before Phase 52 PR1. A stale name here ends every
    # default run by invoking a command that does not exist (or only redirects).
    commands: list = field(
        default_factory=lambda: [
            ("spec", "{slug}"),
            ("build", "{slug}"),
            ("build", "{slug}"),
            ("verify", "{slug}"),
            ("close", "{slug}"),
        ]
    )
    # Pre-declared answers for a known DECISION_NEEDED point, keyed by the
    # command during which it's expected. Two are expected by default: the human review of
    # the specification during `spec` (commands/spec.md § Human Review of Specification) and the approval of the
    # phase during `build` (commands/build.md § The phase gate). Scout's graph approval
    # (context/scout.md § Approval) is another, for a run that starts from a request. Any other
    # undeclared decision point fails the run closed (see run_lifecycle).
    resolutions: dict = field(
        default_factory=lambda: {
            "spec": "A: approve the specification as written, then continue.",
            "build": "Approved: approve the phase as shown, then continue.",
        }
    )
    # Commands where a HALT/ESCALATION marker is an expected, graceful stop
    # rather than a failure — e.g. "close" hitting the PR-creation gate on
    # a local-only fixture with no `gh`/remote (docs/automation-notes.md
    # § PR CLI must be authenticated, or Sparkle halts). Empty by default: a HALT/ESCALATION is a failure unless the
    # caller explicitly says otherwise for that command.
    expected_halt_commands: frozenset = field(default_factory=frozenset)
    # A quality topology to stage as the SUT's .sparkle/quality.md, e.g.
    # benchmark/topologies/small-cli.quality.md (ROADMAP.md Phase 87, Wave 2
    # item 7). None, the default, stages the fixture exactly as checked in: no
    # quality.md, so the run gets the registry's defaults and stays comparable
    # with the baselines.
    quality_topology: Optional[Path] = None

    def run_dir(self) -> Path:
        return safe_run_dir(self.scratch_root, self.label)

    @classmethod
    def from_json(cls, path: Path) -> "RunConfig":
        data = json.loads(Path(path).read_text(encoding="utf-8"))
        data.pop("_comment", None)

        def _resolve(value: str) -> Path:
            # config.example.json's paths are written relative to the repo
            # root (where the procedure says to invoke harness.py from), but
            # plugin_dir/settings_file end up in a `claude` subprocess argv
            # whose cwd is the scratch SUT dir, not the repo root -- a
            # relative path left unresolved here silently points `claude` at
            # the wrong directory. Confirmed live: "." resolved against the
            # SUT dir made `claude` report "Settings file not found:
            # benchmark/settings.template.json". fixture_dir/scratch_root
            # don't need this: stage() consumes them in harness.py's own
            # process, whose cwd is wherever the caller invoked it from.
            p = Path(value)
            return p if p.is_absolute() else (REPO_ROOT / p)

        kwargs = {}
        # Every path field resolves against the repo root, the same way
        # plugin_dir and settings_file always did. fixture_dir and
        # scratch_root were taken as-is, so the example config's relative
        # "benchmark/fixtures/hello-world" resolved against whatever directory
        # the harness was launched from: a missing fixture from anywhere but
        # the repo root, and a scratch dir — which stage() rmtree's — created
        # and deleted under the caller's cwd instead of benchmark/.runs (bug
        # hunt 2026-09-27, BUG-81).
        if "fixture_dir" in data:
            kwargs["fixture_dir"] = _resolve(data["fixture_dir"])
        if "scratch_root" in data:
            kwargs["scratch_root"] = _resolve(data["scratch_root"])
        if "plugin_dir" in data:
            kwargs["plugin_dir"] = _resolve(data["plugin_dir"])
        if data.get("settings_file"):
            kwargs["settings_file"] = _resolve(data["settings_file"])
        if data.get("quality_topology"):
            kwargs["quality_topology"] = _resolve(data["quality_topology"])
        for key in ("label", "model", "permission_mode", "slug", "feature_brief", "resolutions"):
            if key in data and data[key] is not None:
                kwargs[key] = data[key]
        if data.get("commands"):
            kwargs["commands"] = [tuple(c) for c in data["commands"]]
        if data.get("expected_halt_commands"):
            kwargs["expected_halt_commands"] = frozenset(data["expected_halt_commands"])
        return cls(**kwargs)


@dataclass
class PhaseResult:
    command: str
    session_id: str
    started_at: str
    ended_at: str
    status_marker: Optional[str]
    is_error: bool
    cost_usd: Optional[float]
    num_turns: Optional[int]
    duration_ms: Optional[int]
    raw_result_text: str


def _check_subscription_auth() -> None:
    """Refuse to run if a metered-API-key env var is present. Unconditional
    — the Anthropic API is not a supported path for this harness, so there
    is no opt-in to bypass this, same no-override spirit as
    scripts/commit-guard.sh. Checked before any subprocess is spawned."""
    present = [v for v in API_KEY_ENV_VARS if os.environ.get(v)]
    if present:
        raise HarnessHalt(
            f"{', '.join(present)} set in the environment — this harness only supports "
            "your Claude subscription (OAuth), never a metered Anthropic API key. Unset it "
            "and re-run (see benchmark/harness.py module docstring)."
        )


def _force_writable(func, target, _exc) -> None:
    """rmtree error handler: clear the read-only bit and retry the removal.

    Signature serves both `shutil.rmtree(onexc=)` (3.12+) and the older
    `onerror=`, which pass (function, path, exception) and (function, path,
    exc_info) respectively — the third argument is unused either way.
    """
    os.chmod(target, stat.S_IWRITE)
    func(target)


def _rmtree(path: Path) -> None:
    """shutil.rmtree that survives a staged git repository on Windows.

    git marks everything under .git/objects/ read-only, and Windows refuses to
    unlink a read-only file — so a plain rmtree of a run dir dies with
    `PermissionError: [WinError 5] Access is denied:
    …\\.git\\objects\\0c\\1decc…` partway through. POSIX ignores the bit for
    unlink (the containing directory's write permission is what governs), which
    is why this only ever bites on Windows and CI never saw it. Without this,
    neither stage() nor teardown() can remove a run dir there at all.
    """
    if sys.version_info >= (3, 12):
        shutil.rmtree(path, onexc=_force_writable)
    else:
        shutil.rmtree(path, onerror=_force_writable)


def stage(config: RunConfig) -> Path:
    """Copy the pinned fixture into a fresh scratch dir and commit it.

    Deliberately plain copy + `git init` rather than `git worktree add`
    against a checked-in template repo: at this fixture's size (a handful of
    files) the two give the same properties (fast, clean, isolated,
    disposable) and a plain copy avoids the complexity of maintaining a
    nested/bundled git repo inside benchmark/fixtures/.
    """
    run_dir = config.run_dir()
    if run_dir.exists():
        _rmtree(run_dir)
    run_dir.mkdir(parents=True)
    sut_dir = run_dir / "sut"
    shutil.copytree(
        config.fixture_dir,
        sut_dir,
        ignore=shutil.ignore_patterns("__pycache__", "*.pyc", ".pytest_cache"),
    )

    sparkle_config = sut_dir / ".sparkle" / "sparkle-config.md"
    worktree_root = run_dir / "worktrees"
    worktree_root.mkdir(parents=True, exist_ok=True)
    text = sparkle_config.read_text(encoding="utf-8")
    sparkle_config.write_text(
        text.replace(WORKTREE_ROOT_PLACEHOLDER, str(worktree_root) + "/"),
        encoding="utf-8",
    )

    # Before the pinned commit, so the topology is on the metadata branch (main)
    # where every Sparkle command reads it from.
    if config.quality_topology is not None:
        if not Path(config.quality_topology).is_file():
            raise FileNotFoundError(f"quality_topology not found: {config.quality_topology}")
        shutil.copyfile(config.quality_topology, sut_dir / ".sparkle" / "quality.md")

    _run(["git", "init", "-q", "-b", "main"], cwd=sut_dir)
    _run(["git", "add", "-A"], cwd=sut_dir)
    _run(
        ["git", "-c", "user.email=benchmark@sparkle.local", "-c", "user.name=sparkle-benchmark",
         "commit", "-q", "-m", "chore: pinned hello-world baseline"],
        cwd=sut_dir,
    )

    # A real project has an `origin`, and Sparkle cuts every new branch from it
    # (scripts/worktree-setup.sh refuses a base that is not `origin/*`;
    # context/branch-routing.md), reads the metadata branch through
    # origin/HEAD, and pushes the admin and feature branches there. A local
    # bare repository inside the run folder stands in for it, so teardown()
    # removes it with the run. Opening the pull request still stops at close:
    # the remote is not on GitHub.
    origin_dir = run_dir / "origin.git"
    _run(["git", "init", "-q", "--bare", "-b", "main", str(origin_dir)], cwd=run_dir)
    _run(["git", "remote", "add", "origin", str(origin_dir)], cwd=sut_dir)
    _run(["git", "push", "-q", "-u", "origin", "main"], cwd=sut_dir)
    _run(["git", "remote", "set-head", "origin", "main"], cwd=sut_dir)

    # Every build works in a worktree under the root scripts/worktree-root.sh
    # names; its first rule is this file. Pointing it inside the run folder
    # means teardown() removes the worktrees with the run. Written after the
    # commit: `.sparkle/.local/` is gitignored in a real project, and the
    # baseline should not carry it.
    override = sut_dir / ".sparkle" / ".local" / "worktree_root"
    override.parent.mkdir(parents=True, exist_ok=True)
    override.write_text(str(worktree_root) + "\n", encoding="utf-8", newline="\n")
    return sut_dir


def teardown(config: RunConfig, *, keep: bool) -> None:
    """Remove the run's scratch dir unless `keep` is set — e.g. a HALT
    should survive for post-mortem, same as a real build halt leaves its
    worktree in place for resumption rather than deleting it."""
    if keep:
        return
    run_dir = config.run_dir()
    if run_dir.exists():
        _rmtree(run_dir)


def _run(argv: list, cwd: Path, env: Optional[dict] = None) -> subprocess.CompletedProcess:
    # UTF-8 explicitly, not the platform code page — see _dispatch_turn.
    # env=None inherits this process's environment; a caller spawning `claude`
    # passes _clean_subprocess_env() (the c4 agent eval, BUG-268).
    return subprocess.run(
        argv, cwd=cwd, check=True, capture_output=True,
        text=True, encoding="utf-8", errors="replace", env=env,
    )


def _clean_subprocess_env() -> dict:
    """Strip inherited CLAUDE_CODE_*/CLAUDECODE vars before spawning the
    child `claude` process.

    Confirmed live: when this harness itself runs inside a Claude Code
    session (e.g. a maintainer or agent using it interactively rather than
    from a plain shell), the child inherits vars like
    `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` from the HOST session — which
    caused a real live run to ESCALATE ("that tool is disabled in this
    session for subagents") because the *nested* session's own subagent
    dispatches were being counted against the host's depth limit. The child should be a fully independent top-level
    session, not artificially constrained by whatever session happens to be
    spawning it. Verified live that stripping these does not break OAuth
    auth in this environment — `claude` reads credentials from disk/keychain,
    not from these env vars. A no-op when run from a plain shell (a normal
    maintainer's terminal has none of these set to begin with).
    """
    return {k: v for k, v in os.environ.items() if not k.startswith("CLAUDE")}


def build_claude_argv(
    config: RunConfig,
    prompt: str,
    *,
    session_id: str,
    resume: bool,
    model: Optional[str] = None,
) -> list:
    """Pure argv builder — kept separate from execution so it's unit-testable
    without spawning a real `claude` process.

    `model` is the model this turn runs on, as run_lifecycle() chose it; a
    caller that sets none (the c4 agent evals) gets `config.model`."""
    argv = ["claude", "-p", prompt, "--output-format", "json"]
    if resume:
        argv += ["--resume", session_id]
    else:
        argv += ["--session-id", session_id]
    argv += ["--plugin-dir", str(config.plugin_dir)]
    if config.settings_file:
        argv += ["--settings", str(config.settings_file)]
    chosen = model if model is not None else config.model
    if chosen:
        argv += ["--model", chosen]
    argv += ["--permission-mode", config.permission_mode]
    return argv


def _parse_result(stdout: str) -> dict:
    try:
        data = json.loads(stdout)
    except json.JSONDecodeError:
        return {"result": stdout, "is_error": True, "_parse_error": True}
    return data


def _find_status_marker(text: str) -> Optional[str]:
    """The status marker a result text actually reports, or None.

    Three rules, each of which exists because the previous
    "upper-case the whole text and substring-match" version got a specific
    case wrong:

    1. **Case-sensitive.** These are protocol tokens a command echoes back
       verbatim, always upper-case. Matching case-insensitively meant the
       ordinary English words inside a success summary counted: "nothing
       required an escalation and the run did not halt" was classified as
       HALT, and `run_lifecycle` then aborted a run that had succeeded.
       `HALT[A-Z]*` still covers the tense variation ("HALTED") the old
       comment wanted case-insensitivity for.

    2. **Anchored to its line.** A marker counts when it opens its line
       (after optional markdown decoration -- bullet, quote, heading, bold)
       or closes it. A token buried mid-sentence is prose about the marker,
       not the marker.

    3. **Not a denial.** A line that names a token in order to say it did
       NOT happen -- "ESCALATION was never reached", "the phase never
       reached ESCALATION" -- is a mention, not a status. Anchoring
       alone does not catch this: the denial sits at the start of its own
       line, so it anchors perfectly.

    When more than one marker survives, the LAST one in the text wins. The
    old loop returned the first entry of `STATUS_MARKERS`, which is a
    hand-ordered constant, so a phase that printed two markers was resolved
    by list order rather than by what the phase actually ended on.
    """
    best: Optional[tuple] = None
    for marker in STATUS_MARKERS:
        for m in re.finditer(_marker_pattern(marker), text):
            line_start = text.rfind("\n", 0, m.start()) + 1
            line_end = text.find("\n", m.end())
            if line_end == -1:
                line_end = len(text)
            before = text[line_start:m.start()]
            after = text[m.end():line_end]
            opens_line = _LINE_DECORATION.fullmatch(before) is not None
            closes_line = _TRAILING_PUNCTUATION.fullmatch(after) is not None
            if not (opens_line or closes_line):
                continue
            if _DENIAL_BEFORE.search(before) or _DENIAL_AFTER.match(after):
                continue
            if best is None or m.start() > best[0]:
                best = (m.start(), marker)
    return best[1] if best else None


def _now() -> str:
    return datetime.now(timezone.utc).isoformat()


def _append_log(run_dir: Path, label: str, record: dict) -> None:
    log_path = run_dir / f"{label}.harness.log"
    with open(log_path, "a", encoding="utf-8") as f:
        f.write(json.dumps(record) + "\n")


# Phase name the DECISION_NEEDED resolution turn is logged under.
#
# A distinct name rather than a second `phase_end` for the same phase,
# because `metrics.py`'s `phase_windows()` keys its `starts` dict by phase
# name alone: a second `phase_end` for "build" would emit a second window
# reusing the FIRST turn's start timestamp, so the report's `phases` array
# would carry two overlapping entries with the same name. A
# `phase_resolution` record would have been ignored by `phase_windows()`
# entirely, which is tidier but leaves the resolution turn in no window at
# all. A `phase_start`/`phase_end` pair under "<command>:resolution" gets
# the turn its own correctly-bounded window, and needs no change to
# `metrics.py`.
RESOLUTION_PHASE_SUFFIX = ":resolution"


def _is_rate_limited(phase_result: PhaseResult) -> bool:
    """Whether this turn failed *because of* a usage/rate limit.

    The failure gate comes first and is the load-bearing half — see
    `RATE_LIMIT_PATTERNS` for why the other half has to stay textual.
    """
    if not phase_result.is_error:
        return False
    return bool(_RATE_LIMIT_RE.search(phase_result.raw_result_text))


def _dispatch_turn(
    config: RunConfig,
    *,
    phase: str,
    prompt: str,
    resume: bool,
    sut_dir: Path,
    run_dir: Path,
    session_id: str,
    model: str,
    child_env: dict,
    execute,
) -> PhaseResult:
    """Run one `claude` turn, log its start and end, and return its result.

    Extracted so the DECISION_NEEDED resolution turn goes through exactly
    the same parse-record-check path as the turn that raised the decision;
    it previously went through none of it (BUG-25).
    """
    argv = build_claude_argv(config, prompt, session_id=session_id, resume=resume, model=model)

    started_at = _now()
    _append_log(run_dir, config.label, {
        "event": "phase_start", "phase": phase, "timestamp": started_at, "model": model,
        "session_id": session_id,
    })

    # encoding="utf-8": `claude` writes UTF-8. With text=True alone, Windows
    # decodes with the locale code page (cp1252), which cannot decode some
    # UTF-8 bytes (0x8f, the tail of "✏"); the reader thread died, stdout came
    # back None, and json.loads(None) hid the cause (smoke run 2026-09-27).
    # errors="replace" keeps one bad byte from ever doing that again.
    proc = execute(
        argv, cwd=sut_dir, env=child_env, capture_output=True,
        text=True, encoding="utf-8", errors="replace",
    )
    ended_at = _now()
    result = _parse_result(proc.stdout)
    text = result.get("result", "") if isinstance(result, dict) else str(result)
    marker = _find_status_marker(text)
    is_error = bool(result.get("is_error")) if isinstance(result, dict) else True

    phase_result = PhaseResult(
        command=phase,
        session_id=session_id,
        started_at=started_at,
        ended_at=ended_at,
        status_marker=marker,
        is_error=is_error,
        cost_usd=result.get("total_cost_usd") if isinstance(result, dict) else None,
        num_turns=result.get("num_turns") if isinstance(result, dict) else None,
        duration_ms=result.get("duration_ms") if isinstance(result, dict) else None,
        raw_result_text=text,
    )
    _append_log(run_dir, config.label, {
        "event": "phase_end", "phase": phase, "timestamp": ended_at,
        "session_id": session_id, "model": model, "status_marker": marker,
        "is_error": is_error, "cost_usd": phase_result.cost_usd, "num_turns": phase_result.num_turns,
        # Truncated so a stalled/narrating phase (no marker, no error —
        # exactly what happened on the first live run) is diagnosable
        # from the harness log alone, without archaeology through
        # ~/.claude/projects/*.jsonl to find the actual result text.
        "result_excerpt": text[:500],
    })
    return phase_result


def _guard_turn(
    phase_result: PhaseResult,
    *,
    run_dir: Path,
    command: str,
    description: str,
    expected_halt_commands: frozenset,
) -> None:
    """Raise HarnessHalt if this turn is one the run cannot proceed past.

    DECISION_NEEDED returns without raising — resolving it is the caller's
    job, and it must stay ahead of the `is_error` check, as it was before
    this was a function.
    """
    if _is_rate_limited(phase_result):
        raise HarnessHalt(
            f"{description} hit a subscription usage/rate limit — not a Sparkle bug. "
            f"Wait for the window to reset and re-run. See {run_dir}"
        )
    if phase_result.status_marker == "DECISION_NEEDED":
        return
    if phase_result.is_error:
        raise HarnessHalt(f"{description} ended with an error — see {run_dir}")
    if (phase_result.status_marker in ("HALT", "ESCALATION")
            and command not in expected_halt_commands):
        raise HarnessHalt(
            f"{description} ended with {phase_result.status_marker} — see {run_dir}"
        )


# The model each command runs on, so a run measures what Sparkle recommends and
# not whatever the person's own default happens to be (the 2026-11-14 run ran on
# Fable 5.2 because nothing was passed). The rule is
# context/model-selection-strategy.md, Command-Level Model Selection, the one
# hooks/session-notice.sh warns by: `spec` runs on Opus; `build`, `verify` and
# `close` run on the `model` Scout's graph gives the task. Any other command, and
# a task with no usable graph entry, runs on Opus: the pin is never empty.
SPEC_MODEL = "opus"
FALLBACK_MODEL = "opus"
TASK_MODEL_COMMANDS = frozenset({"build", "verify", "close"})
_TASK_MODELS = ("opus", "sonnet", "haiku")


def read_task_model(config: RunConfig, sut_dir: Path) -> Optional[str]:
    """The `model` Scout's approved graph gives `config.slug`, read with the plugin's
    own scripts/task-model.sh, or None when it gives none.

    task-model.sh reads the feature's name from the task file, so it is asked
    of the task's branch (`<type>/<slug>`, which `spec` creates) and the answer
    is None before `spec` has run. None also covers a missing `bash` and any
    answer outside opus/sonnet/haiku: the caller falls back, it never guesses."""
    script = Path(config.plugin_dir) / "scripts" / "task-model.sh"
    try:
        refs = _run(
            ["git", "for-each-ref", "--format=%(refname:short)", f"refs/heads/*/{config.slug}"],
            cwd=sut_dir,
        ).stdout.split()
        if not refs:
            return None
        # The bash found on PATH, by full path: on Windows a bare "bash" is resolved from
        # System32 first, which is WSL's launcher (no distro installed), not Git Bash.
        bash = shutil.which("bash")
        if bash is None:
            return None
        proc = subprocess.run(
            [bash, script.as_posix(), Path(sut_dir).as_posix(), config.slug, refs[0]],
            capture_output=True, text=True, encoding="utf-8", errors="replace",
        )
    except (OSError, subprocess.SubprocessError):
        return None
    if proc.returncode != 0:
        return None
    for line in proc.stdout.splitlines():
        if line.startswith("model: "):
            value = line[len("model: "):].strip()
            return value if value in _TASK_MODELS else None
    return None


def command_model(config: RunConfig, command: str, sut_dir: Path, task_model=read_task_model) -> str:
    """The `--model` value for one command: the config's `model` when it sets one (it
    overrides every command), else the table above."""
    if config.model:
        return config.model
    if command in TASK_MODEL_COMMANDS:
        model = task_model(config, sut_dir)
        if not model:
            print(f"warning: no model for task '{config.slug}' in Scout's graph, so "
                  f"'{command}' runs on {FALLBACK_MODEL}", file=sys.stderr)
        return model or FALLBACK_MODEL
    if command == "spec":
        return SPEC_MODEL
    return FALLBACK_MODEL


def keep_log(config: RunConfig) -> Optional[Path]:
    """Copy the run's harness log from its run folder to the scratch root, beside it, and
    return the copy (None when there is no log). teardown() removes the run folder, and
    the log is the only record metrics.py can read a run's sessions from, so a run that
    is not kept leaves this copy behind. Point metrics.py at it with
    `--run-dir <scratch root> --label <label>`."""
    log = config.run_dir() / f"{config.label}.harness.log"
    if not log.is_file():
        return None
    dest = Path(config.scratch_root) / log.name
    shutil.copyfile(log, dest)
    return dest


def run_lifecycle(config: RunConfig, *, execute=subprocess.run, task_model=read_task_model) -> list:
    """Drive `config.commands` in sequence via `claude -p`, one fresh session per command.

    Each command starts its own session (`--session-id`, a new uuid), the way
    Sparkle tells a person to run it, so a command's context is not carried and
    paid for by the next. Only a DECISION_NEEDED resolution turn resumes
    (`--resume`), and it resumes the session of the command that asked.
    Each turn also names its model (`command_model()`), so the run never
    inherits the person's default.

    `execute` and `task_model` are injected so tests can stub the `claude` call
    and the model lookup; production callers leave both as they are.
    """
    _check_subscription_auth()
    sut_dir = stage(config)
    run_dir = config.run_dir()
    results: list = []
    child_env = _clean_subprocess_env()
    turn = dict(sut_dir=sut_dir, run_dir=run_dir, child_env=child_env, execute=execute)

    for command, args_template in config.commands:
        args = args_template.format(slug=config.slug, brief=config.feature_brief)
        prompt = f"/sparkle:{command} {args}".strip()
        session_id = str(uuid.uuid4())
        model = command_model(config, command, sut_dir, task_model)

        phase = _dispatch_turn(
            config, phase=command, prompt=prompt, resume=False,
            session_id=session_id, model=model, **turn,
        )
        results.append(phase)
        _guard_turn(
            phase, run_dir=run_dir, command=command, description=f"'{command}'",
            expected_halt_commands=config.expected_halt_commands,
        )

        if phase.status_marker != "DECISION_NEEDED":
            continue

        resolution = config.resolutions.get(command)
        if resolution is None:
            raise HarnessHalt(
                f"DECISION_NEEDED during '{command}' with no pre-declared resolution — "
                "failing closed rather than guessing an answer (see benchmark/README.md)."
            )
        # Re-dispatch with the resolution appended, the way a human answers the
        # question commands/build.md tells the session to ask (its "Ask
        # the human yourself"). Its result used
        # to be dropped on the floor — never parsed, never checked for
        # `is_error`, never logged — so a resolution turn that failed
        # outright left the run reporting the phase as a success.
        resolution_phase = f"{command}{RESOLUTION_PHASE_SUFFIX}"
        resolved = _dispatch_turn(
            config, phase=resolution_phase, prompt=f"resolutions: {resolution}",
            resume=True, session_id=session_id, model=model, **turn,
        )
        results.append(resolved)
        _guard_turn(
            resolved, run_dir=run_dir, command=command,
            description=f"the resolution turn for '{command}'",
            expected_halt_commands=config.expected_halt_commands,
        )
        if resolved.status_marker == "DECISION_NEEDED":
            # One pre-declared answer, one re-dispatch. A second decision
            # point has no declared answer, so it fails closed for the same
            # reason the first one does rather than looping.
            raise HarnessHalt(
                f"the resolution turn for '{command}' raised a second DECISION_NEEDED — "
                "failing closed rather than guessing an answer (see benchmark/README.md)."
            )

    return results


def main() -> int:
    import argparse

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--config", type=Path, help="JSON config, see benchmark/config.example.json")
    parser.add_argument("--label", help="overrides the config's label; required without --config")
    parser.add_argument("--slug", default="hello-world-greeting-arg")
    parser.add_argument("--keep", action="store_true", help="keep the scratch dir even on success")
    args = parser.parse_args()

    if args.config:
        config = RunConfig.from_json(args.config)
        if args.label:
            config.label = args.label
    else:
        if not args.label:
            parser.error("--label is required without --config")
        config = RunConfig(label=args.label, slug=args.slug)
    # Pessimistic until the run proves otherwise. `failed` used to start False
    # and be set only by the HarnessHalt handler, so any OTHER exception — a
    # subprocess error, a KeyboardInterrupt, a bug — reached `finally` with
    # failed still False and teardown() deleted the run dir: the scratch SUT,
    # its worktrees and the harness log, i.e. the whole post-mortem, for
    # exactly the runs that most need one (bug hunt 2026-09-27, BUG-82; the
    # mirror image of Phase 85's BUG-54 in smoke.py).
    failed = True
    try:
        results = run_lifecycle(config)
        for phase in results:
            print(f"{phase.command}: {phase.status_marker or '(no marker)'} "
                  f"turns={phase.num_turns} cost=${phase.cost_usd}", file=sys.stderr)
        failed = False
    except HarnessHalt as e:
        print(f"HALT: {e}", file=sys.stderr)
        return 1
    finally:
        teardown(config, keep=args.keep or failed)
    return 0


if __name__ == "__main__":
    sys.exit(main())
