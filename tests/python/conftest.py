"""Make templates/*.py and benchmark/*.py importable without turning either
into a package.

templates/ ships verbatim into consumer projects (/sparkle:ignite copies it), so
it must stay dependency-free, plain scripts — no __init__.py, no setup.py.
benchmark/ is a dev-only tool (ROADMAP.md Phase 14) with the same
plain-script shape. Tests import both by adding their directories to
sys.path instead.
"""

import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO_ROOT / "templates"))
sys.path.insert(0, str(REPO_ROOT / "benchmark"))
