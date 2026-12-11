# PLAYBOOK: BUILD MODE
Goal: Checkpoint, implement cleanly, validate with gate.py, update state, give short test steps.
1. Run `python harness/ops.py checkpoint --msg "<short task>"` BEFORE editing files.
2. Implement changes in `src/`:
   - Register any new Remotes or Tags in `src/shared/Contracts.luau` (and update `STUDIO_TAGS.md` if new Tags/Attributes were added).
   - Use `Contracts.Remotes.<Name>` and `Contracts.Tags.<Name>` in Luau code.
   - Do NOT delete existing files/systems unless explicitly approved in PLAN.
3. Run `python harness/gate.py <changed_files>` (or `python harness/gate.py`).
   - If `FAIL`: fix ONLY reported hard errors and re-run (MAX 2 retries; if still failing, STOP and ask user).
   - If `PASS` (even with warnings): proceed.
4. Record progress (0-token CLI):
   - `python harness/mem.py log-action --mode BUILD --summary "<short EN summary>" --files "<comma-separated>"`
   - `python harness/mem.py set-state --task "<completed task>" --next "<suggested next test or feature>"`
   - If an architectural decision was made, run `python harness/mem.py log-decision ...`.
5. Reply in user's language:
   - Skip line-by-line code walkthroughs.
   - Give 2-3 concrete steps to Playtest in Roblox Studio (and note if Shared Core files were touched).
