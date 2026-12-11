# PLAYBOOK: LEARN MODE
Goal: Close confirmed bug, distill 1-line reusable lesson, prepare clean handover.
1. Run `python harness/mem.py open-bugs` to identify the matching `BUG-XXX` ID.
2. Run:
   `python harness/mem.py close-bug BUG-XXX --cause "<root cause>" --fix "<what fixed it>" --lesson "<1-line rule starting with [System]>" --tags "<#tags>"`
3. Update state: `python harness/mem.py set-state --task "Closed BUG-XXX" --next "Ready for next task"`.
4. Reply in user's language in 2-3 lines:
   - Confirm bug ID closed and show the distilled lesson saved to `logs/LESSONS.md`.
   - Remind user to open a **New Chat** before the next task to keep tokens light.
