#!/usr/bin/env python3
"""
Safe Operations Engine for roblox-ai-harness.
- `checkpoint`: Snapshots code/config into .harness_snapshots/ (works with or without Git).
- `undo`: Restores the latest snapshot cleanly in 1 command (never destroys Git history).
- `zones`: Detects currently modified feature folders & flags Shared Core touches.
- `sync`: Runs gate.py -> commits staged/modified files -> pulls (rebase) -> pushes if remote exists.
"""

from __future__ import annotations

import argparse
import datetime as dt
import json
import shutil
import subprocess
import sys
from pathlib import Path
from typing import List, Optional

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")

ROOT = Path(__file__).resolve().parent.parent
SNAP_ROOT = ROOT / ".harness_snapshots"
MAX_SNAPSHOTS = 10

TRACKED_TARGETS = [
    "src",
    "default.project.json",
    "STUDIO_TAGS.md",
    "SPEC.md",
]

SHARED_CORE_PREFIXES = (
    "src/shared/",
    "src/server/Boot.server.luau",
    "src/client/Boot.client.luau",
    "default.project.json",
    "STUDIO_TAGS.md",
)


def run_git(args: List[str]) -> Optional[subprocess.CompletedProcess]:
    try:
        return subprocess.run(
            ["git", *args],
            cwd=ROOT,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
    except FileNotFoundError:
        return None


def prune_snapshots() -> None:
    if not SNAP_ROOT.exists():
        return
    snaps = sorted([p for p in SNAP_ROOT.iterdir() if p.is_dir() and p.name.startswith("snap_")])
    for old in snaps[:-MAX_SNAPSHOTS]:
        shutil.rmtree(old, ignore_errors=True)


def cmd_checkpoint(args: argparse.Namespace) -> int:
    SNAP_ROOT.mkdir(parents=True, exist_ok=True)
    ts = dt.datetime.now().strftime("%Y%m%d_%H%M%S_%f")
    snap_dir = SNAP_ROOT / f"snap_{ts}"
    payload_dir = snap_dir / "files"
    payload_dir.mkdir(parents=True, exist_ok=True)

    saved_items: List[str] = []
    for rel in TRACKED_TARGETS:
        src_path = ROOT / rel
        if not src_path.exists():
            continue
        dst_path = payload_dir / rel
        if src_path.is_dir():
            shutil.copytree(src_path, dst_path)
        else:
            dst_path.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src_path, dst_path)
        saved_items.append(rel)

    meta = {
        "id": snap_dir.name,
        "created_at": dt.datetime.now().strftime("%Y-%m-%d %H:%M:%S"),
        "message": args.msg or "auto-checkpoint",
        "items": saved_items,
    }
    (snap_dir / "meta.json").write_text(json.dumps(meta, indent=2), encoding="utf-8")
    prune_snapshots()
    print(f"CHECKPOINT_OK {snap_dir.name} ({meta['message']})")
    return 0


def cmd_undo(_: argparse.Namespace) -> int:
    if not SNAP_ROOT.exists():
        print("UNDO_ERR: no checkpoints available")
        return 1
    snaps = sorted([p for p in SNAP_ROOT.iterdir() if p.is_dir() and p.name.startswith("snap_")])
    if not snaps:
        print("UNDO_ERR: no checkpoints available")
        return 1

    latest = snaps[-1]
    meta_file = latest / "meta.json"
    meta = json.loads(meta_file.read_text(encoding="utf-8")) if meta_file.exists() else {}
    payload_dir = latest / "files"

    for rel in TRACKED_TARGETS:
        target = ROOT / rel
        snap_src = payload_dir / rel
        if target.is_dir():
            shutil.rmtree(target, ignore_errors=True)
        elif target.exists():
            target.unlink()

        if snap_src.is_dir():
            shutil.copytree(snap_src, target)
        elif snap_src.exists():
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(snap_src, target)

    shutil.rmtree(latest, ignore_errors=True)
    print(f"UNDO_OK restored {latest.name} ({meta.get('message', '')})")
    return 0


def cmd_zones(_: argparse.Namespace) -> int:
    if not (ROOT / ".git").exists():
        print("ZONES: git not initialized")
        return 0
    res = run_git(["status", "--porcelain"])
    if res is None:
        print("ZONES_ERR: git is not installed on this machine")
        return 1
    if res.returncode != 0:
        print(f"ZONES_ERR: {res.stderr.strip()}")
        return 1

    changed = []
    for line in res.stdout.splitlines():
        if len(line) >= 4:
            path = line[3:].strip().strip('"')
            changed.append(path)

    if not changed:
        print("ZONES: working tree clean")
        return 0

    shared = [p for p in changed if any(p == pref or p.startswith(pref) for pref in SHARED_CORE_PREFIXES)]
    features = sorted({
        "/".join(p.split("/")[:4])
        for p in changed
        if p.startswith(("src/server/Features/", "src/client/Features/"))
    })
    print(
        f"ZONES: changed={len(changed)} | features={features or ['none']} "
        f"| shared_core_touched={len(shared)}"
    )
    if shared:
        print(f"  SHARED_CORE: {', '.join(shared[:5])}")
    return 0


def cmd_sync(args: argparse.Namespace) -> int:
    if not (ROOT / ".git").exists():
        print("SYNC_ERR: git repo not initialized (run `git init` first)")
        return 1

    gate = subprocess.run(
        [sys.executable, str(ROOT / "harness" / "gate.py")],
        cwd=ROOT,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if gate.returncode != 0:
        print("SYNC_BLOCKED: gate.py failed")
        print(gate.stdout.strip())
        return 1

    st = run_git(["status", "--porcelain"])
    if st is None:
        print("SYNC_ERR: git is not installed on this machine")
        return 1
    status = st.stdout.strip()
    committed = False
    if status:
        run_git(["add", "-A"])
        msg = args.msg.strip() if args.msg else f"sync: {dt.datetime.now().strftime('%Y-%m-%d %H:%M')}"
        c_res = run_git(["commit", "-m", msg])
        if c_res is None or c_res.returncode != 0:
            detail = (c_res.stderr or c_res.stdout).strip() if c_res else "git missing"
            print(f"SYNC_ERR commit failed: {detail}")
            return 1
        committed = True

    rem = run_git(["remote"])
    remotes = [r.strip() for r in (rem.stdout if rem else "").splitlines() if r.strip()]
    if "origin" not in remotes:
        note = "committed locally" if committed else "already clean"
        print(f"SYNC_OK ({note}; no git remote 'origin' configured yet)")
        return 0

    br = run_git(["rev-parse", "--abbrev-ref", "HEAD"])
    branch = br.stdout.strip() if br else "main"

    ls_rem = run_git(["ls-remote", "--heads", "origin", branch])
    if ls_rem and ls_rem.returncode == 0 and ls_rem.stdout.strip():
        pull = run_git(["pull", "--rebase", "origin", branch])
        if pull is None or pull.returncode != 0:
            run_git(["rebase", "--abort"])
            print("SYNC_CONFLICT: pull --rebase hit a conflict and was safely aborted. Resolve manually before syncing.")
            return 1

    push = run_git(["push", "-u", "origin", branch])
    if push is None or push.returncode != 0:
        detail = (push.stderr or push.stdout).strip() if push else "git missing"
        print(f"SYNC_ERR push failed: {detail}")
        return 1

    print(f"SYNC_OK pushed branch '{branch}' to origin")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="roblox-ai-harness Safe Ops Engine")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_cp = sub.add_parser("checkpoint", help="Create pre-edit rollback snapshot")
    p_cp.add_argument("--msg", default="auto-checkpoint")
    p_cp.set_defaults(func=cmd_checkpoint)

    p_undo = sub.add_parser("undo", help="Restore latest checkpoint snapshot")
    p_undo.set_defaults(func=cmd_undo)

    p_zones = sub.add_parser("zones", help="Inspect active changed feature zones & Shared Core touches")
    p_zones.set_defaults(func=cmd_zones)

    p_sync = sub.add_parser("sync", help="Run gate.py, commit, safely pull --rebase, and push")
    p_sync.add_argument("--msg", default="")
    p_sync.set_defaults(func=cmd_sync)

    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
