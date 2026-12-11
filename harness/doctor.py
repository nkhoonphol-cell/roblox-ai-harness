#!/usr/bin/env python3
"""
Roblox AI Harness Environment Doctor.
Checks Python, Git, Rokit/Rojo/Selene/StyLua (including Windows ~/.rokit/bin fallback),
Rojo serve port (34872), default.project.json paths, Contracts.luau, and Git hooks.
"""

from __future__ import annotations

import json
import platform
import shutil
import socket
import subprocess
import sys
from pathlib import Path
from typing import Optional, Tuple

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")

ROOT = Path(__file__).resolve().parent.parent
ROJO_PORT = 34872


def find_tool(name: str) -> Optional[str]:
    found = shutil.which(name)
    if found:
        return found
    home = Path.home()
    for c in (home / ".rokit" / "bin" / name, home / ".rokit" / "bin" / f"{name}.exe"):
        if c.exists():
            return str(c)
    return None


def tool_version(exe: str) -> str:
    try:
        res = subprocess.run(
            [exe, "--version"],
            capture_output=True,
            text=True,
            timeout=5,
            encoding="utf-8",
            errors="replace",
        )
        out = (res.stdout or res.stderr).strip().splitlines()
        return out[0] if out else "installed"
    except Exception:
        return "installed"


def check_port(host: str, port: int) -> bool:
    try:
        with socket.create_connection((host, port), timeout=0.35):
            return True
    except OSError:
        return False


def check_git_state() -> Tuple[str, str]:
    git_exe = find_tool("git")
    if not git_exe:
        return "MISSING", "Install Git (https://git-scm.com/)"
    if not (ROOT / ".git").exists():
        return "WARN", "Not a git repo yet (run `git init`)"
    try:
        branch = subprocess.run(
            [git_exe, "rev-parse", "--abbrev-ref", "HEAD"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        ).stdout.strip() or "(unborn)"
        uname = subprocess.run(
            [git_exe, "config", "user.name"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        ).stdout.strip()
        uemail = subprocess.run(
            [git_exe, "config", "user.email"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        ).stdout.strip()
        if not uname or not uemail:
            return "WARN", f"branch={branch}, git user.name/email not configured"
        return "OK", f"branch={branch}, user={uname}"
    except Exception as exc:
        return "WARN", f"git check error: {exc}"


def check_project_json() -> Tuple[str, str]:
    pj = ROOT / "default.project.json"
    if not pj.exists():
        return "FAIL", "default.project.json missing"
    try:
        data = json.loads(pj.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        return "FAIL", f"invalid JSON: {exc}"

    missing_paths = []

    def walk(node):
        if isinstance(node, dict):
            if "$path" in node:
                p = ROOT / node["$path"]
                if not p.exists():
                    missing_paths.append(node["$path"])
            for v in node.values():
                walk(v)

    walk(data.get("tree", {}))
    if missing_paths:
        return "FAIL", f"missing $path targets: {', '.join(missing_paths)}"
    return "OK", "all $path directories valid"


def main() -> int:
    print(f"DOCTOR | OS={platform.system()} | Python={sys.version.split()[0]}")
    hard_issues = 0
    soft_issues = 0

    pj_status, pj_msg = check_project_json()
    print(f"  [{pj_status}] default.project.json: {pj_msg}")
    if pj_status == "FAIL":
        hard_issues += 1

    contracts = ROOT / "src" / "shared" / "Contracts.luau"
    if contracts.exists():
        print("  [OK] src/shared/Contracts.luau: present")
    else:
        print("  [FAIL] src/shared/Contracts.luau: missing")
        hard_issues += 1

    g_status, g_msg = check_git_state()
    print(f"  [{g_status}] git: {g_msg}")
    if g_status == "MISSING":
        hard_issues += 1
    elif g_status == "WARN":
        soft_issues += 1

    hook = ROOT / ".git" / "hooks" / "pre-commit"
    if (ROOT / ".git").exists():
        if hook.exists():
            print("  [OK] pre-commit hook: installed")
        else:
            print("  [WARN] pre-commit hook: not installed (run `python harness/install_hooks.py`)")
            soft_issues += 1

    for tool, required in [("rokit", False), ("rojo", True), ("selene", False), ("stylua", False)]:
        exe = find_tool(tool)
        if exe:
            ver = tool_version(exe)
            in_path = shutil.which(tool) is not None
            path_note = "" if in_path else " (in ~/.rokit/bin; restart IDE to add to PATH)"
            print(f"  [OK] {tool}: {ver}{path_note}")
        else:
            tag = "MISSING" if required else "OPTIONAL"
            hint = "run `rokit install`" if tool != "rokit" else "install via winget/brew"
            print(f"  [{tag}] {tool}: not found ({hint})")
            if required:
                hard_issues += 1
            else:
                soft_issues += 1

    if check_port("127.0.0.1", ROJO_PORT):
        print(f"  [OK] rojo serve: listening on port {ROJO_PORT}")
    else:
        print(f"  [INFO] rojo serve: not running (start with `rojo serve` before connecting Studio)")

    if hard_issues:
        print(f"SUMMARY: NEEDS_SETUP (hard_issues={hard_issues}, optional_warnings={soft_issues})")
        return 1
    if soft_issues:
        print(f"SUMMARY: READY_WITH_WARNINGS (optional_warnings={soft_issues})")
        return 0
    print("SUMMARY: ALL_READY")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
