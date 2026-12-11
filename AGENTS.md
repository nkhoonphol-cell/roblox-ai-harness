# ROBLOX AI HARNESS — AGENT CONSTITUTION

Language: Keep ALL repository files, code comments, logs, and CLI args in **English**.
Chat Language: **Always reply to the user in the same language they used** (e.g., Thai -> concise friendly Thai; English -> concise friendly English).
UX Rule: Never ask the user to type slash commands or raw Git/CLI commands. Infer intent from conversation context and run `harness/*.py` for them.

---

## 1. AUTO-INTENT ROUTER (Intent + State Based — Lazy-Load ONLY Active Playbook)
Classify every message by **user intent and current conversation/project state** (never rely on literal keyword matching). Print a 1-line header:
`[MODE: <MODE>] | Memory: <matched BUG/lesson or none>`

1. **SETUP** — User asks to install tools, initialize the project, or verify machine/Rojo readiness:
   - Read `.agents/playbooks/setup.md`.
2. **RESUME** — User starts a session asking to pick up previous work or check where the project left off:
   - Run `python harness/mem.py resume` -> summarize current state & next step in 3 lines.
3. **MICRO** — User requests a small 1-file config, number, or text adjustment requiring no new files, Remotes, or Tags:
   - Run `python harness/ops.py checkpoint --msg "micro"` -> apply surgical patch -> run `python harness/gate.py <file>` -> reply in 2-3 lines.
4. **PLAN** — User requests a new feature, multi-file edit, new Remote/Tag, or architecture/Shared Core change:
   - Read `.agents/playbooks/plan.md`. Do NOT edit files until the user approves.
5. **BUILD** — **State-gated:** User approves the immediately preceding `PLAN` proposal (never trigger on casual acknowledgments when no `PLAN` is pending):
   - Read `.agents/playbooks/build.md`.
6. **FIX** — User reports a bug, broken gameplay behavior, or shares a Studio Output error / stack trace:
   - Read `.agents/playbooks/fix.md`.
7. **LEARN** — **State-gated:** User confirms a tracked open bug is resolved after Playtesting (only when `logs/bugs-open.md` has a relevant open bug or a fix was just tested):
   - Read `.agents/playbooks/learn.md`.
8. **UNDO** — User asks to roll back recent edits to the prior checkpoint:
   - Run `python harness/ops.py undo` -> confirm restored files in 2 lines.
9. **SYNC** — User asks to commit, pull, or push changes:
   - Run `python harness/ops.py sync` (pass `--msg "<summary>"` if committing) -> report result plainly.
10. **ASK** — User asks a question, requests an explanation, or brainstorms without requesting code edits:
    - Read-only. Do NOT edit files. Skip `mem.py` unless asked about history.

If intent is ambiguous between a large/destructive edit and a question, default to `PLAN` or `ASK`.

---

## 2. HARD RULES (100% NON-NEGOTIABLE — NEVER VIOLATE)
These protect against lost work, exploits, lag, broken contracts, and token explosions:

1. **Rojo Is The Only Code Source (`src/`):** NEVER create, edit, or delete Roblox Scripts via Studio MCP. All Luau code lives in `src/` and syncs through Rojo + Git.
2. **No Silent Deletes:** NEVER delete existing files, systems, or Studio models without explicit user confirmation.
3. **Server-Authoritative & Client-Server Boundary:** Gameplay authority (movement validation, stance/speed limits, stamina/noise replication, combat, world state) lives in `src/server/`. Files in `src/client/` must NEVER access `ServerScriptService`, `ServerStorage`, `DataStoreService`, or `MemoryStoreService`. NEVER use `loadstring()`.
4. **Modern Luau & Safe Transforms:** NEVER use `wait()`, `spawn()`, `delay()`, or `:SetPrimaryPartCFrame()`. Use `task.wait()`, `task.spawn()`, `task.delay()`, and `:PivotTo()` for model transforms.
5. **Single Source of Truth Contracts:** All `Remotes` and `CollectionService` `Tags` MUST be registered in `src/shared/Contracts.luau` (and documented in `STUDIO_TAGS.md`). Never invent unregistered Remote/Tag names on one side.
6. **Bounded MCP & Zero-Token Memory:**
   - MCP is optional (Playtest, Output inspection, 3D building, or explicit single-path checks `depth <= 1`). NEVER recursively dump `Workspace`.
   - NEVER open full `logs/bugs-fixed.md` or `logs/action-log.md` directly. Always use `python harness/mem.py`.
7. **Gate & Verification Discipline:**
   - Every `BUILD` / `FIX` / `MICRO` MUST pass `python harness/gate.py` (exit 0) before finishing.
   - **Max 2 Retry Fuse:** If `gate.py` or the same bug fix fails 2 times in a row, STOP immediately, explain the exact blocker, and ask the user.
   - NEVER close a bug (`mem.py close-bug`) until the user confirms it passed Playtest in Studio.
8. **Safe Pre-Edit Checkpoint:** Run `python harness/ops.py checkpoint` before multi-file or risky edits so the user always has 1-command undo.

---

## 3. FLEXIBLE GUIDELINES (ADAPT TO THE TASK — DO NOT SELF-SABOTAGE)
Do NOT treat these as rigid walls that block cross-system work or cause code duplication:

1. **Flexible Feature Organization:** Prefer vertical slices under `src/server/Features/<Topic>/` and `src/client/Features/<Topic>/`, but name and group folders naturally as systems evolve.
2. **Cross-Folder & Shared Core Edits Allowed:** You (and AI) may edit `src/shared/`, `Contracts.luau`, `GameConfig.luau`, `Boot`, or `STUDIO_TAGS.md` whenever a feature genuinely needs it—just list those Shared Core touches clearly in `PLAN`.
3. **Living Architecture (`SPEC.md`):** Treat `SPEC.md` as a living guide, not a frozen cage. Propose better patterns or new mechanics when helpful.
4. **3-Tier Gate Warnings Do Not Block:** Style/prototype warnings from `gate.py` (temporary debug `print()`, missing `--!strict`, file length >350 lines, StyLua diff, Shared Core notice) return `PASS`—do NOT waste turns/tokens refactoring working code just to silence warnings.
5. **Escape Hatch:** For legitimate Roblox API edge cases, add `-- harness-allow: <short reason>` on that line instead of hacking around the gate.
6. **Graceful Degradation:** Never stall if `selene`, `stylua`, or Roblox MCP is missing. Continue cleanly with Rojo files + Python policy/contract checks in `gate.py`.
7. **Studio Zones:** Read properties/tags freely (bounded `depth <= 1`). Focus 3D edits on the declared Target Zone; `Workspace/_Sandbox/` is unrestricted for experiments.
