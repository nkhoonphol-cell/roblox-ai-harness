# PLAYBOOK: FIX MODE
Goal: Root-cause fix with minimal diff, safe checkpoint, and zero regression.
1. Extract error/system keywords and run:
   - `python harness/mem.py find <keywords>`
   - `python harness/mem.py open-bugs`
2. Run `python harness/ops.py checkpoint --msg "before fix"`.
3. If this bug is not already listed in `open-bugs`, log it immediately:
   `python harness/mem.py add-bug --title "<short EN title>" --symptom "<error/behavior>" --files "<suspected file>" --tags "#client #camera"`
4. Read ONLY the targeted lines (<=150 lines) of suspected file(s). Apply a minimal, surgical patch.
5. Run `python harness/gate.py <changed_files>` (MAX 2 retries on FAIL).
6. Update state: `python harness/mem.py set-state --task "Fixing <BUG-ID>" --next "User Playtest verification"`.
7. Reply in user's language:
   - Explain root cause in 1-2 simple lines.
   - Give exact Playtest steps and remind user to confirm once verified so the bug can be closed and saved as a lesson.
   - Do NOT call `close-bug` until user confirms.
