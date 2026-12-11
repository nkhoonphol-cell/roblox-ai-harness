#!/usr/bin/env python3
"""
Roblox Code-Control & Contract Gate (3-Tier Anti-Self-Sabotage Design)
- HARD ERRORS (exit 1):
    * Deprecated APIs: wait(), spawn(), delay(), :SetPrimaryPartCFrame()
    * Security / Boundary: loadstring(), client accessing server-only Services
    * Contract Mismatch: hardcoded GetTagged/HasTag/AddTag/Remotes:WaitForChild/FindFirstChild
      referencing a Tag or Remote NOT registered in src/shared/Contracts.luau
    * Selene errors (when selene is installed)
- SOFT WARNINGS (exit 0 — never block prototyping):
    * Raw print(), missing --!strict/--!nonstrict header, file > 350 lines
    * Hardcoded literal Tag/Remote that exists in Contracts.luau (suggests Contracts.* reference)
    * Shared Core file touched (Contracts/Boot/Config/Project)
    * StyLua formatting diff (auto-fixable via `--fix`)
- ESCAPE HATCH: Add `-- harness-allow: <reason>` on any line to bypass custom rules on that line.
- GRACEFUL FALLBACK: Missing selene/stylua binaries are skipped cleanly.
"""

from __future__ import annotations

import argparse
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import List, Set, Tuple

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")

ROOT = Path(__file__).resolve().parent.parent
SRC_DIR = ROOT / "src"
CONTRACTS_FILE = SRC_DIR / "shared" / "Contracts.luau"
MAX_DISPLAY_ERRORS = 5
MAX_FILE_LINES_WARN = 350

SHARED_CORE_PREFIXES = (
    "src/shared/",
    "src/server/Boot.server.luau",
    "src/client/Boot.client.luau",
    "default.project.json",
    "STUDIO_TAGS.md",
)

RE_COMMENT_ALLOW = re.compile(r"--\s*harness-allow\b")
RE_LINE_COMMENT = re.compile(r"^\s*--")
RE_WAIT = re.compile(r"(?<![\w.:])wait\s*\(")
RE_SPAWN = re.compile(r"(?<![\w.:])spawn\s*\(")
RE_DELAY = re.compile(r"(?<![\w.:])delay\s*\(")
RE_SET_PRIMARY = re.compile(r":SetPrimaryPartCFrame\s*\(")
RE_LOADSTRING = re.compile(r"(?<![\w.:])loadstring\s*\(")
RE_CLIENT_FORBIDDEN_SERVICE = re.compile(
    r'GetService\s*\(\s*["\'](ServerScriptService|ServerStorage|DataStoreService|MemoryStoreService)["\']\s*\)'
)
RE_RAW_PRINT = re.compile(r"(?<![\w.:])print\s*\(")
RE_TYPE_HEADER = re.compile(r"^--!(strict|nonstrict|nocheck)\b")

RE_TAG_SINGLE_ARG = re.compile(
    r':(?:GetTagged|GetInstanceAddedSignal|GetInstanceRemovedSignal)\s*\(\s*["\']([^"\']+)["\']\s*\)'
)
RE_TAG_SECOND_ARG = re.compile(
    r':(?:HasTag|AddTag|RemoveTag)\s*\([^,]+,\s*["\']([^"\']+)["\']\s*\)'
)
RE_REMOTE_LOOKUP = re.compile(
    r'\b[Rr]emotes\s*:(?:WaitForChild|FindFirstChild)\s*\(\s*["\']([^"\']+)["\']'
)


def strip_inline_comment(line: str) -> str:
    in_single = False
    in_double = False
    i = 0
    n = len(line)
    while i < n:
        ch = line[i]
        if ch == "\\" and (in_single or in_double):
            i += 2
            continue
        if ch == "'" and not in_double:
            in_single = not in_single
        elif ch == '"' and not in_single:
            in_double = not in_double
        elif ch == "-" and not in_single and not in_double and i + 1 < n and line[i + 1] == "-":
            return line[:i]
        i += 1
    return line


def parse_contracts() -> Tuple[Set[str], Set[str]]:
    remotes: Set[str] = set()
    tags: Set[str] = set()
    if not CONTRACTS_FILE.exists():
        return remotes, tags

    text = CONTRACTS_FILE.read_text(encoding="utf-8", errors="replace")

    def extract_table_values(block_name: str) -> Set[str]:
        found: Set[str] = set()
        m = re.search(rf"\b{block_name}\s*=\s*\{{", text)
        if not m:
            return found
        pos = m.end()
        depth = 1
        end = pos
        while end < len(text) and depth > 0:
            ch = text[end]
            if ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
            end += 1
        body = text[pos : end - 1]
        for line in body.splitlines():
            clean = strip_inline_comment(line)
            for val in re.findall(r'=\s*["\']([^"\']+)["\']', clean):
                found.add(val)
        return found

    remotes = extract_table_values("Remotes")
    tags = extract_table_values("Tags")
    return remotes, tags


def find_bin(name: str) -> str | None:
    found = shutil.which(name)
    if found:
        return found
    for suffix in ("", ".exe"):
        cand = Path.home() / ".rokit" / "bin" / f"{name}{suffix}"
        if cand.exists():
            return str(cand)
    return None


def get_staged_luau_files() -> List[Path]:
    try:
        res = subprocess.run(
            ["git", "diff", "--cached", "--name-only", "--diff-filter=ACMR"],
            cwd=ROOT,
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
        )
        if res.returncode != 0:
            return []
        files = []
        for rel in res.stdout.splitlines():
            p = ROOT / rel.strip()
            if p.suffix in (".luau", ".lua") and p.exists():
                files.append(p)
        return files
    except FileNotFoundError:
        return []


def collect_target_files(paths: List[str], staged: bool) -> List[Path]:
    if staged:
        return get_staged_luau_files()
    if paths:
        out: List[Path] = []
        for raw in paths:
            p = Path(raw)
            if not p.is_absolute():
                p = (Path.cwd() / p).resolve()
            if p.is_dir():
                out.extend(sorted(p.rglob("*.luau")))
                out.extend(sorted(p.rglob("*.lua")))
            elif p.exists() and p.suffix in (".luau", ".lua"):
                out.append(p)
        return out
    if not SRC_DIR.exists():
        return []
    return sorted(list(SRC_DIR.rglob("*.luau")) + list(SRC_DIR.rglob("*.lua")))


def rel_str(p: Path) -> str:
    try:
        return p.resolve().relative_to(ROOT.resolve()).as_posix()
    except ValueError:
        return p.as_posix()


def is_shared_core(rel: str) -> bool:
    return any(rel == pref or rel.startswith(pref) for pref in SHARED_CORE_PREFIXES)


def check_custom_policies(
    files: List[Path],
    valid_remotes: Set[str],
    valid_tags: Set[str],
    explicit_targets: bool,
) -> Tuple[List[str], List[str]]:
    errors: List[str] = []
    warnings: List[str] = []
    has_contracts = bool(valid_remotes or valid_tags)

    for f in files:
        rel = rel_str(f)
        is_client = "/client/" in f"/{rel}" or rel.startswith("src/client/")
        is_logger = f.name.lower() == "logger.luau"
        is_contracts_file = f.resolve() == CONTRACTS_FILE.resolve()

        if explicit_targets and is_shared_core(rel):
            warnings.append(f"{rel}:1 [SHARED_CORE] Shared Core file modified")

        try:
            lines = f.read_text(encoding="utf-8", errors="replace").splitlines()
        except OSError as exc:
            errors.append(f"{rel}:0 [READ_ERR] {exc}")
            continue

        if len(lines) > MAX_FILE_LINES_WARN:
            warnings.append(f"{rel}:1 [FILE_LONG] {len(lines)} lines (consider splitting module)")

        has_type_header = any(RE_TYPE_HEADER.match(l.strip()) for l in lines[:3])
        if lines and not has_type_header:
            warnings.append(f"{rel}:1 [NO_TYPE_HEADER] Optional: add --!strict or --!nonstrict")

        for idx, raw_line in enumerate(lines, start=1):
            if RE_COMMENT_ALLOW.search(raw_line):
                continue
            if RE_LINE_COMMENT.match(raw_line):
                continue

            code = strip_inline_comment(raw_line)
            if not code.strip():
                continue

            if RE_WAIT.search(code):
                errors.append(f"{rel}:{idx} [DEPRECATED_WAIT] Use task.wait() instead of wait()")
            if RE_SPAWN.search(code):
                errors.append(f"{rel}:{idx} [DEPRECATED_SPAWN] Use task.spawn() instead of spawn()")
            if RE_DELAY.search(code):
                errors.append(f"{rel}:{idx} [DEPRECATED_DELAY] Use task.delay() instead of delay()")
            if RE_SET_PRIMARY.search(code):
                errors.append(f"{rel}:{idx} [DEPRECATED_PRIMARY_CFRAME] Use :PivotTo() instead of :SetPrimaryPartCFrame()")
            if RE_LOADSTRING.search(code):
                errors.append(f"{rel}:{idx} [UNSAFE_LOADSTRING] Avoid loadstring() for security")
            if is_client and RE_CLIENT_FORBIDDEN_SERVICE.search(code):
                errors.append(f"{rel}:{idx} [CLIENT_SERVER_BOUNDARY] Client script must not access server-only service")

            if has_contracts and not is_contracts_file:
                for tag_name in RE_TAG_SINGLE_ARG.findall(code) + RE_TAG_SECOND_ARG.findall(code):
                    if tag_name not in valid_tags:
                        errors.append(
                            f"{rel}:{idx} [UNKNOWN_TAG] Tag '{tag_name}' not registered in src/shared/Contracts.luau"
                        )
                    else:
                        warnings.append(
                            f"{rel}:{idx} [LITERAL_TAG] Prefer Contracts.Tags.{tag_name} over raw string '{tag_name}'"
                        )

                for rem_name in RE_REMOTE_LOOKUP.findall(code):
                    if rem_name not in valid_remotes:
                        errors.append(
                            f"{rel}:{idx} [UNKNOWN_REMOTE] Remote '{rem_name}' not registered in src/shared/Contracts.luau"
                        )
                    else:
                        warnings.append(
                            f"{rel}:{idx} [LITERAL_REMOTE] Prefer Contracts.Remotes.{rem_name} over raw string '{rem_name}'"
                        )

            if not is_logger and RE_RAW_PRINT.search(code):
                warnings.append(f"{rel}:{idx} [RAW_PRINT] Consider Logger.debug/info instead of raw print()")

    return errors, warnings


def run_selene(files: List[Path]) -> Tuple[List[str], List[str]]:
    exe = find_bin("selene")
    if not exe or not files:
        return [], []
    cmd = [exe, "--display-style=quiet", *[str(f) for f in files]]
    res = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
    errors: List[str] = []
    warnings: List[str] = []
    for line in (res.stdout + "\n" + res.stderr).splitlines():
        s = line.strip()
        if not s:
            continue
        if "error[" in s.lower():
            errors.append(f"[SELENE] {s}")
        elif "warning[" in s.lower():
            warnings.append(f"[SELENE] {s}")
    return errors, warnings


def run_stylua(files: List[Path], auto_fix: bool) -> List[str]:
    exe = find_bin("stylua")
    if not exe or not files:
        return []
    cmd = [exe] if auto_fix else [exe, "--check"]
    cmd.extend(str(f) for f in files)
    res = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
    if res.returncode != 0 and not auto_fix:
        return ["[STYLUA] Formatting diff detected (run `python harness/gate.py --fix` to auto-format)"]
    return []


def main() -> int:
    parser = argparse.ArgumentParser(description="Roblox 3-Tier Code & Contract Gate")
    parser.add_argument("paths", nargs="*", help="Optional target files or folders (default: src/)")
    parser.add_argument("--staged", action="store_true", help="Check only git-staged .luau files")
    parser.add_argument("--quick", action="store_true", help="Run fast Python policy + contract checks only")
    parser.add_argument("--fix", action="store_true", help="Auto-format with StyLua if installed")
    parser.add_argument("-v", "--verbose", action="store_true", help="Show warnings")
    args = parser.parse_args()

    files = collect_target_files(args.paths, args.staged)
    if not files:
        print("PASS (no luau files to check)")
        return 0

    valid_remotes, valid_tags = parse_contracts()
    errors, warnings = check_custom_policies(
        files,
        valid_remotes=valid_remotes,
        valid_tags=valid_tags,
        explicit_targets=bool(args.paths or args.staged),
    )

    if not args.quick:
        sel_err, sel_warn = run_selene(files)
        errors.extend(sel_err)
        warnings.extend(sel_warn)
        warnings.extend(run_stylua(files, auto_fix=args.fix))

    if errors:
        print(f"FAIL ({len(errors)} error{'s' if len(errors) != 1 else ''})")
        for item in errors[:MAX_DISPLAY_ERRORS]:
            print(f"  - {item}")
        if len(errors) > MAX_DISPLAY_ERRORS:
            print(f"  ... +{len(errors) - MAX_DISPLAY_ERRORS} more (fix top errors first)")
        return 1

    if warnings:
        print(f"PASS (warnings: {len(warnings)}; use -v to inspect)")
        if args.verbose:
            for w in warnings[:10]:
                print(f"  ~ {w}")
            if len(warnings) > 10:
                print(f"  ... +{len(warnings) - 10} more warnings")
    else:
        print("PASS")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
