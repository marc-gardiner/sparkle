"""Make templates/*.py importable without turning templates/ into a package.

templates/ ships verbatim into consumer projects (/sparkle:init copies it), so
it must stay dependency-free, plain scripts — no __init__.py, no setup.py.
Tests import them by adding templates/ to sys.path instead.
"""

import sys
from pathlib import Path

TEMPLATES_DIR = Path(__file__).resolve().parent.parent.parent / "templates"
sys.path.insert(0, str(TEMPLATES_DIR))
