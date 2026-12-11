#!/usr/bin/env python3
"""
Zero-Token-Overhead Memory & Log CLI for roblox-ai-harness.
Commands: find, open-bugs, add-bug, close-bug, log-action, log-decision, set-state, resume, status
"""

from __future__ import annotations

import argparse
import datetime as dt
import re
import subprocess
import sys
from pathlib import Path
from typing import List

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
if hasattr(sys.stderr, "reconfigure"):
    sys.stderr.reconfigure(encoding="utf-8", errors="replace")

ROOT = Path(__file__).resolve().parent.parent
LOGS_DIR = ROOT / "logs"
ARCHIVE_DIR = LOGS_DIR / "archive"
STATE_FILE = LOGS_DIR / "STATE.md"
LESSONS_FILE = LOGS_DIR / "LESSONS.md"
BUGS_OPEN_FILE = LOGS_DIR / "bugs-open.md"
BUGS_FIXED_FILE = LOGS_DIR / "bugs-fixed.md"
ACTION_LOG_FILE = LOGS_DIR / "action-log.md"
DECISIONS_FILE = LOGS_DIR / "decisions.md"

MAX_FIXED_BEFORE_ARCHIVE = 30
ARCHIVE_BATCH_FIXED = 20
MAX_ACTIONS_BEFORE_ARCHIVE = 50
ARCHIVE_BATCH_ACTIONS = 30
MAX_FIND_RESULTS = 5


def now_str() -> str:
    return dt.datetime.now().strftime("%Y-%m-%d %H:%M")


def today_str() -> str:
    return dt.datetime.now().strftime("%Y-%m-%d")


def month_str() -> str:
    return dt.datetime.now().strftime("%Y-%m")


def ensure_logs() -> None:
    LOGS_DIR.mkdir(parents=True, exist_ok=True)
    ARCHIVE_DIR.mkdir(parents=True, exist_ok=True)
    if not STATE_FILE.exists():
        STATE_FILE.write_text(
            "# Current Session State\n- **Updated:** -\n- **Last Task:** Initialized\n- **Target Zone:** -\n- **Next Step:** Run setup or start first feature\n",
            encoding="utf-8",
        )
    if not LESSONS_FILE.exists():
        LESSONS_FILE.write_text("# Lessons Learned (Auto-Read via mem.py)\n", encoding="utf-8")
    if not BUGS_OPEN_FILE.exists():
        BUGS_OPEN_FILE.write_text("# Open Bugs\n", encoding="utf-8")
    if not BUGS_FIXED_FILE.exists():
        BUGS_FIXED_FILE.write_text("# Fixed Bugs (Post-Mortem)\n", encoding="utf-8")
    if not ACTION_LOG_FILE.exists():
        ACTION_LOG_FILE.write_text(
            "# AI Action Log\n\n| Date-Time | Mode | Summary | Files |\n| :--- | :--- | :--- | :--- |\n",
            encoding="utf-8",
        )
    if not DECISIONS_FILE.exists():
        DECISIONS_FILE.write_text("# Architectural Decisions (ADR)\n", encoding="utf-8")


def split_sections(text: str) -> tuple[str, List[str]]:
    lines = text.splitlines(keepends=True)
    header_lines: List[str] = []
    sections: List[List[str]] = []
    current: List[str] | None = None
    for line in lines:
        if line.startswith("## "):
            if current is not None:
                sections.append(current)
            current = [line]
        else:
            if current is None:
                header_lines.append(line)
            else:
                current.append(line)
    if current is not None:
        sections.append(current)
    return "".join(header_lines), ["".join(s).strip() for s in sections]


def next_bug_id() -> str:
    max_num = 0
    pattern = re.compile(r"\bBUG-(\d+)\b")
    candidates = [BUGS_OPEN_FILE, BUGS_FIXED_FILE] + list(ARCHIVE_DIR.glob("bugs-*.md"))
    for path in candidates:
        if path.exists():
            text = path.read_text(encoding="utf-8", errors="replace")
            for m in pattern.finditer(text):
                max_num = max(max_num, int(m.group(1)))
    return f"BUG-{max_num + 1:03d}"


def cmd_find(args: argparse.Namespace) -> int:
    ensure_logs()
    terms = [t.lower().lstrip("#") for t in args.keywords if t.strip()]
    if not terms:
        print("MEM: provide at least 1 keyword")
        return 0

    hits: List[str] = []

    for line in LESSONS_FILE.read_text(encoding="utf-8", errors="replace").splitlines():
        s = line.strip()
        if s.startswith("- ") and any(t in s.lower() for t in terms):
            hits.append(f"[LESSON] {s[2:]}")

    _, open_secs = split_sections(BUGS_OPEN_FILE.read_text(encoding="utf-8", errors="replace"))
    for sec in open_secs:
        if any(t in sec.lower() for t in terms):
            title = sec.splitlines()[0].replace("## ", "").strip()
            hits.append(f"[OPEN] {title}")

    _, fixed_secs = split_sections(BUGS_FIXED_FILE.read_text(encoding="utf-8", errors="replace"))
    for sec in reversed(fixed_secs):
        if any(t in sec.lower() for t in terms):
            lines = [l.strip() for l in sec.splitlines() if l.strip()]
            title = lines[0].replace("## ", "").strip()
            cause = next((l for l in lines if "Cause:" in l), "")
            snippet = f"{title} | {cause}" if cause else title
            hits.append(f"[FIXED] {snippet}")

    if not hits:
        print("MEM: no prior matches")
        return 0

    limit = args.limit or MAX_FIND_RESULTS
    for h in hits[:limit]:
        print(h)
    if len(hits) > limit:
        print(f"... +{len(hits) - limit} more matches")
    return 0


def cmd_open_bugs(_: argparse.Namespace) -> int:
    ensure_logs()
    _, secs = split_sections(BUGS_OPEN_FILE.read_text(encoding="utf-8", errors="replace"))
    if not secs:
        print("OPEN_BUGS: none")
        return 0
    for sec in secs:
        first = sec.splitlines()[0].replace("## ", "").strip()
        print(f"- {first}")
    return 0


def cmd_add_bug(args: argparse.Namespace) -> int:
    ensure_logs()
    bug_id = next_bug_id()
    entry = (
        f"\n## [{bug_id}] {args.title.strip()}\n"
        f"- **Reported:** {now_str()} | **By:** {args.reporter}\n"
        f"- **Symptom/Error:** {args.symptom.strip()}\n"
        f"- **Suspected Files:** {args.files.strip() or 'TBD'}\n"
        f"- **Tags:** {args.tags.strip() or '#general'}\n"
    )
    with BUGS_OPEN_FILE.open("a", encoding="utf-8", newline="\n") as f:
        f.write(entry)
    print(f"LOGGED {bug_id} -> logs/bugs-open.md")
    return 0


def auto_archive_fixed() -> int:
    header, secs = split_sections(BUGS_FIXED_FILE.read_text(encoding="utf-8", errors="replace"))
    if len(secs) <= MAX_FIXED_BEFORE_ARCHIVE:
        return 0
    to_archive = secs[:ARCHIVE_BATCH_FIXED]
    remaining = secs[ARCHIVE_BATCH_FIXED:]
    arch_file = ARCHIVE_DIR / f"bugs-fixed-{month_str()}.md"
    if not arch_file.exists():
        arch_file.write_text(f"# Archived Fixed Bugs ({month_str()})\n", encoding="utf-8")
    with arch_file.open("a", encoding="utf-8", newline="\n") as f:
        for s in to_archive:
            f.write("\n" + s + "\n")
    new_body = header.rstrip() + "\n\n" + "\n\n".join(remaining) + "\n"
    BUGS_FIXED_FILE.write_text(new_body, encoding="utf-8", newline="\n")
    return len(to_archive)


def cmd_close_bug(args: argparse.Namespace) -> int:
    ensure_logs()
    bug_id = args.bug_id.upper().strip()
    header, open_secs = split_sections(BUGS_OPEN_FILE.read_text(encoding="utf-8", errors="replace"))

    matched: str | None = None
    kept: List[str] = []
    for sec in open_secs:
        if f"[{bug_id}]" in sec.splitlines()[0]:
            matched = sec
        else:
            kept.append(sec)

    if matched is None:
        print(f"ERR: {bug_id} not found in logs/bugs-open.md")
        return 1

    open_out = header.rstrip() + "\n"
    if kept:
        open_out += "\n" + "\n\n".join(kept) + "\n"
    BUGS_OPEN_FILE.write_text(open_out, encoding="utf-8", newline="\n")

    title_line = matched.splitlines()[0]
    orig_tags = ""
    for line in matched.splitlines():
        if "**Tags:**" in line:
            orig_tags = line.split("**Tags:**", 1)[1].strip()
    tags = args.tags.strip() if args.tags else (orig_tags or "#general")

    fixed_entry = (
        f"\n{title_line}\n"
        f"- **Fixed:** {today_str()} | **Tags:** {tags}\n"
        f"- **Cause:** {args.cause.strip()}\n"
        f"- **Fix:** {args.fix.strip()}\n"
    )
    with BUGS_FIXED_FILE.open("a", encoding="utf-8", newline="\n") as f:
        f.write(fixed_entry)

    lesson_note = ""
    if args.lesson and args.lesson.strip():
        lesson_clean = args.lesson.strip()
        existing = LESSONS_FILE.read_text(encoding="utf-8", errors="replace")
        if lesson_clean.lower() not in existing.lower():
            with LESSONS_FILE.open("a", encoding="utf-8", newline="\n") as f:
                f.write(f"- {lesson_clean} ({bug_id})\n")
            lesson_note = " (+LESSONS.md)"

    archived = auto_archive_fixed()
    arch_note = f" [archived {archived} old]" if archived else ""
    print(f"CLOSED {bug_id} -> bugs-fixed.md{lesson_note}{arch_note}")
    return 0


def cmd_log_action(args: argparse.Namespace) -> int:
    ensure_logs()
    summary = args.summary.replace("|", "/").strip()
    files = args.files.replace("|", "/").strip() or "-"
    row = f"| {now_str()} | {args.mode.upper()} | {summary} | `{files}` |\n"
    with ACTION_LOG_FILE.open("a", encoding="utf-8", newline="\n") as f:
        f.write(row)

    lines = ACTION_LOG_FILE.read_text(encoding="utf-8", errors="replace").splitlines(keepends=True)
    header_lines = [l for l in lines if not re.match(r"^\|\s*\d{4}-\d{2}-\d{2}", l)]
    data_lines = [l for l in lines if re.match(r"^\|\s*\d{4}-\d{2}-\d{2}", l)]
    if len(data_lines) > MAX_ACTIONS_BEFORE_ARCHIVE:
        arch_file = ARCHIVE_DIR / f"action-log-{month_str()}.md"
        if not arch_file.exists():
            arch_file.write_text(
                f"# Archived Action Log ({month_str()})\n\n| Date-Time | Mode | Summary | Files |\n| :--- | :--- | :--- | :--- |\n",
                encoding="utf-8",
            )
        with arch_file.open("a", encoding="utf-8", newline="\n") as af:
            af.writelines(data_lines[:ARCHIVE_BATCH_ACTIONS])
        ACTION_LOG_FILE.write_text(
            "".join(header_lines) + "".join(data_lines[ARCHIVE_BATCH_ACTIONS:]),
            encoding="utf-8",
            newline="\n",
        )
    print("ACTION_LOGGED")
    return 0


def cmd_log_decision(args: argparse.Namespace) -> int:
    ensure_logs()
    _, secs = split_sections(DECISIONS_FILE.read_text(encoding="utf-8", errors="replace"))
    adr_id = f"ADR-{len(secs) + 1:03d}"
    entry = (
        f"\n## [{adr_id}] {args.title.strip()} ({today_str()})\n"
        f"- **Decision:** {args.decision.strip()}\n"
        f"- **Why:** {args.why.strip()}\n"
    )
    with DECISIONS_FILE.open("a", encoding="utf-8", newline="\n") as f:
        f.write(entry)
    print(f"DECISION_LOGGED {adr_id}")
    return 0


def cmd_set_state(args: argparse.Namespace) -> int:
    ensure_logs()
    content = (
        "# Current Session State\n"
        f"- **Updated:** {now_str()}\n"
        f"- **Last Task:** {args.task.strip()}\n"
        f"- **Target Zone:** {args.zone.strip() or '-'}\n"
        f"- **Next Step:** {args.next.strip()}\n"
    )
    STATE_FILE.write_text(content, encoding="utf-8", newline="\n")
    print("STATE_UPDATED")
    return 0


def cmd_resume(_: argparse.Namespace) -> int:
    ensure_logs()
    print("=== RESUME HANDOVER ===")
    for line in STATE_FILE.read_text(encoding="utf-8", errors="replace").splitlines():
        if line.strip() and not line.startswith("#"):
            print(line)

    _, open_secs = split_sections(BUGS_OPEN_FILE.read_text(encoding="utf-8", errors="replace"))
    if open_secs:
        titles = [s.splitlines()[0].replace("## ", "").strip() for s in open_secs[:3]]
        print(f"- **Open Bugs ({len(open_secs)}):** " + "; ".join(titles))
    else:
        print("- **Open Bugs:** none")

    if (ROOT / ".git").exists():
        try:
            branch = subprocess.run(
                ["git", "rev-parse", "--abbrev-ref", "HEAD"],
                cwd=ROOT,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
            ).stdout.strip()
            dirty = subprocess.run(
                ["git", "status", "--porcelain"],
                cwd=ROOT,
                capture_output=True,
                text=True,
                encoding="utf-8",
                errors="replace",
            ).stdout.splitlines()
            print(f"- **Git:** branch={branch or 'unborn'}, modified_files={len(dirty)}")
        except Exception:
            pass
    return 0


def cmd_status(_: argparse.Namespace) -> int:
    ensure_logs()
    _, open_secs = split_sections(BUGS_OPEN_FILE.read_text(encoding="utf-8", errors="replace"))
    _, fixed_secs = split_sections(BUGS_FIXED_FILE.read_text(encoding="utf-8", errors="replace"))
    lessons = [
        l for l in LESSONS_FILE.read_text(encoding="utf-8", errors="replace").splitlines()
        if l.strip().startswith("- ")
    ]
    actions = [
        l for l in ACTION_LOG_FILE.read_text(encoding="utf-8", errors="replace").splitlines()
        if re.match(r"^\|\s*\d{4}-\d{2}-\d{2}", l)
    ]
    print(
        f"STATUS: open_bugs={len(open_secs)} | fixed_bugs={len(fixed_secs)} "
        f"| lessons={len(lessons)} | actions={len(actions)}"
    )
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="roblox-ai-harness Memory & Log CLI")
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_find = sub.add_parser("find", help="Search LESSONS + open/fixed bugs concisely")
    p_find.add_argument("keywords", nargs="+")
    p_find.add_argument("--limit", type=int, default=MAX_FIND_RESULTS)
    p_find.set_defaults(func=cmd_find)

    p_open = sub.add_parser("open-bugs", help="List currently open bugs")
    p_open.set_defaults(func=cmd_open_bugs)

    p_add = sub.add_parser("add-bug", help="Log a new open bug")
    p_add.add_argument("--title", required=True)
    p_add.add_argument("--symptom", required=True)
    p_add.add_argument("--files", default="")
    p_add.add_argument("--tags", default="#general")
    p_add.add_argument("--reporter", default="local")
    p_add.set_defaults(func=cmd_add_bug)

    p_close = sub.add_parser("close-bug", help="Move bug to fixed and optionally add lesson")
    p_close.add_argument("bug_id")
    p_close.add_argument("--cause", required=True)
    p_close.add_argument("--fix", required=True)
    p_close.add_argument("--lesson", default="")
    p_close.add_argument("--tags", default="")
    p_close.set_defaults(func=cmd_close_bug)

    p_act = sub.add_parser("log-action", help="Append concise action log row")
    p_act.add_argument("--mode", default="BUILD")
    p_act.add_argument("--summary", required=True)
    p_act.add_argument("--files", default="")
    p_act.set_defaults(func=cmd_log_action)

    p_dec = sub.add_parser("log-decision", help="Record an architecture/design decision")
    p_dec.add_argument("--title", required=True)
    p_dec.add_argument("--decision", required=True)
    p_dec.add_argument("--why", required=True)
    p_dec.set_defaults(func=cmd_log_decision)

    p_state = sub.add_parser("set-state", help="Update 5-line session handover state")
    p_state.add_argument("--task", required=True)
    p_state.add_argument("--next", required=True)
    p_state.add_argument("--zone", default="-")
    p_state.set_defaults(func=cmd_set_state)

    p_resume = sub.add_parser("resume", help="Print compact handover summary for new chat")
    p_resume.set_defaults(func=cmd_resume)

    p_stat = sub.add_parser("status", help="Show 1-line log counts")
    p_stat.set_defaults(func=cmd_status)

    args = parser.parse_args()
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
