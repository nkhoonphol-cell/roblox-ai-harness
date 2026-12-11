#!/usr/bin/env python3
"""Install a fast, non-annoying Git pre-commit hook running `harness/gate.py --staged --quick`."""

from __future__ import annotations

import stat
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GIT_HOOKS = ROOT / ".git" / "hooks"
HOOK_PATH = GIT_HOOKS / "pre-commit"

HOOK_SCRIPT = """#!/bin/sh
# roblox-ai-harness pre-commit gate (fast policy + contract check; warnings never block)
if command -v python >/dev/null 2>&1; then
    python harness/gate.py --staged --quick
else
    python3 harness/gate.py --staged --quick
fi
"""


def main() -> int:
    if not (ROOT / ".git").exists():
        print("INFO: No .git folder found yet. Run `git init` first, then re-run this script.")
        return 1
    GIT_HOOKS.mkdir(parents=True, exist_ok=True)
    HOOK_PATH.write_text(HOOK_SCRIPT, encoding="utf-8", newline="\n")
    try:
        mode = HOOK_PATH.stat().st_mode
        HOOK_PATH.chmod(mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
    except OSError:
        pass
    print(f"OK: Installed pre-commit hook at {HOOK_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
