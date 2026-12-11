# PLAYBOOK: SETUP MODE
Goal: Inspect machine, install missing tools safely, and verify Rojo sync.

## Hard Setup Guardrails
- Install ONLY from trusted official sources (`winget`, `brew`, or official Rokit/Rojo releases).
- Ask user confirmation before system-level installs (e.g., `winget install`) or modifying user `PATH`.
- NEVER overwrite existing `git config --global user.name` or `user.email`.
- Max 2 Retry Fuse: if an install/PATH issue fails twice, stop and give the user a 1-step manual action (e.g., restart IDE).

## Steps
1. Run `python harness/doctor.py` first. Never guess what is missing.
2. If **Rokit** is missing:
   - Show the exact official command and ask user to approve (note Windows UAC prompt if using `winget`):
     - Windows: `winget install -e --id Rojo.Rokit` (or official PowerShell installer from `rojo-rbx/rokit`)
     - macOS/Linux: `brew install rojo-rbx/tap/rokit`
   - After install on Windows, if `rokit` is not yet in `PATH`, invoke `%USERPROFILE%\.rokit\bin\rokit.exe` directly or ask user to restart IDE once.
3. Run `rokit install` (installs pinned `rojo`, `selene`, `stylua` from `rokit.toml`).
4. Run `rojo plugin install` to install the Rojo plugin into Roblox Studio (tell user to restart Studio if it was already open).
5. If Git repo is initialized, run `python harness/install_hooks.py`. If Git `user.name`/`user.email` are unset, ask the user for their name/email and set local repo config.
6. Re-run `python harness/doctor.py` and explain the remaining 1-click user step in Roblox Studio (`File -> Avatar Settings -> Rig Type -> R6`, then `Plugins -> Rojo -> Connect` after starting `rojo serve`).
