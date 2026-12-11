# roblox-ai-harness

> **⚠️ ALPHA / WORK IN PROGRESS:** This project is not 100% finished yet (alpha) and is still under active development. Expect ongoing improvements across the AI coding harness, Luau guidelines, and bundled R6 starter systems.

A Rojo-first, token-optimized **AI harness for coding Roblox Lua / Luau** (`AGENTS.md` + `harness/` + `Contracts.luau`), bundled with a modular R6 Open-World starter kit (camera, movement, stealth, procedural animation, and HUD).

## Harness Architecture (`AGENTS.md` + `harness/`) — Core Idea
- **Intent Router (`AGENTS.md` + `.agents/playbooks/`):** Routes natural-language requests into `SETUP`, `RESUME`, `MICRO`, `PLAN`, `BUILD`, `FIX`, `LEARN`, `UNDO`, `SYNC`, or `ASK`.
- **Back-End Engine (`harness/`):**
  - `doctor.py` — Checks Python, Git, Rokit/Rojo/Selene/StyLua, Rojo port (`34872`), `default.project.json`, and Git hooks.
  - `gate.py` — 3-Tier validator: Hard Errors (deprecated APIs, client-server boundary, Selene errors, unregistered Remotes/Tags vs `Contracts.luau`) vs Soft Warnings.
  - `ops.py` — Automatic pre-edit checkpoints (`.harness_snapshots/`), 1-command `undo`, changed feature `zones` inspection, and safe Git `sync`.
  - `mem.py` — Zero-token log search, bug lifecycle, lesson distillation, auto-archiving, and compact session `resume`.
  - `install_hooks.py` — Installs a fast Git pre-commit hook (`gate.py --staged --quick`).
- **Single Source of Truth (`src/shared/Contracts.luau`):** Central registry for all `Remotes` and `CollectionService` `Tags`. `Boot.server.luau` auto-creates Remotes from it, and `gate.py` verifies code against it.

## Bundled R6 Open-World Starter Systems (`src/`)
- **Avatar (`src/server/Features/Avatar/`):** `ForceBlockyR6` ensures blocky R6 proportions and warns if the Studio place is still set to R15.
- **Camera (`src/client/Features/Camera/`):** Scriptable R6 camera (`CameraController`, `CameraBoot`) supporting TPS exploration, mouse-wheel zoom, `LeftAlt` Shift Lock, `T` shoulder swap, `B`/`MouseButton2` aim, `V` True First Person, and Spherecast wall-clipping prevention.
- **Procedural R6 Animation (`src/client/Features/Animation/`, `src/server/Features/Animation/`):** `R6AnimationController` + `HeadLookService` for Motor6D head look, upper-body pitch/twist, 8-way hip strafe, procedural crawl, crouch, lean, and aim/melee poses.
- **Movement & Stealth (`src/client/Features/Movement/`, `src/client/Features/Stealth/`, `src/server/Features/`):** Dynamic `LeftShift` sprint with stamina, `LeftControl` slow walk, 3-level stance (`Stand` / `Crouch` / `Crawl`) with overhead clearance checks, `Q`/`E` leaning, and server-authoritative speed/noise attributes.
- **HUD (`src/client/Features/UI/`):** Minimal `StaminaHudController` and `ActionHudController` with stance badges and stealth noise wave.

## Quick Start
1. Run `python harness/doctor.py` to check tools (`rojo`, `selene`, `stylua`, `git`).
2. Run `rokit install` if any Roblox CLI tools are missing, and `python harness/install_hooks.py` to enable the pre-commit gate.
3. In Roblox Studio, set **File -> Avatar Settings -> Rig Type -> R6**, start `rojo serve`, and connect via the Rojo plugin.
4. See [START_HERE.md](START_HERE.md) for AI workflow prompts in English or Thai.
