# LIVING ARCHITECTURE — ROBLOX AI HARNESS (R6 OPEN WORLD)

*(Living guide: evolve mechanics freely; keep R6 rig invariants, performance, and server-authority intact.)*

## Core Concept
- **Target Rig:** Strict R6 Blocky (`ForceBlockyR6.server.luau` enforces classic/woman blocky proportions; configure **Avatar Settings -> Rig Type -> R6** in Roblox Studio).
- **Gameplay Pillar:** Casual Open-World exploration paired with responsive Stealth, Movement, Camera, and Procedural R6 Animation systems.

## Implemented Core Systems
- **Scriptable Camera (`CameraController` + `CameraBoot`):**
  - Smooth TPS exploration with mouse-wheel zoom bounds, right-click orbit/aim, `LeftAlt` Shift Lock, `T` shoulder swap, Spherecast anti-wall-clipping, and `V` toggle into True First Person (head/accessory visibility management + downward pitch fade).
  - Dynamic sprint FOV boost, run bob, and lean roll/offset integration.
- **Movement & Stamina (`SprintController` + `SprintService`):**
  - Smooth acceleration/deceleration, `LeftShift` sprint, `LeftControl` slow walk, directional speed multipliers under Shift Lock, stamina drain/regen/exhaustion states, and turn banking.
  - Server-side rate-limited validation (`SetSprintState`, `SetSlowWalkState`) and `NoiseLevel` / `MaxAllowedSpeed` attributes.
- **Stealth & Stance (`CrouchController` + `LeanController` + `CrouchService`):**
  - 3-level Stance (`Stand` / `Crouch` / `Crawl`) with 2-level overhead Spherecast clearance checks before standing up, plus `Q`/`E` leaning (`LeanDirection` attribute, disabled while crawling).
  - Server-authoritative speed & noise attributes (`SetStanceState`).
- **Procedural R6 Animation (`R6AnimationController` + `HeadLookService`):**
  - Combines Roblox R6 `AnimationTrack` playback (`src/shared/R6Animations.luau`) with procedural Motor6D posing: camera-following head look (replicated via `UpdateHeadLook`), upper-body pitch/twist, 8-way hip strafing, procedural R6 crawl, crouch seam-tuck, lean tilt, and melee/aim poses.
- **Minimal HUD (`StaminaHudController` + `ActionHudController`):**
  - Auto-fading `CanvasGroup` stamina bar with damage/drain trail and exhausted pulse.
  - Compact stance/movement indicator with 5-bar symmetric stealth noise wave and mini-badges.

## Workspace Zone Layout (Convention)
- `Workspace/` — Main open-world map and gameplay geometry
- `Workspace/_Sandbox/` — Unrestricted experimentation and prototyping zone

## Standard Log Tags
- Side: `#server`, `#client`, `#shared`, `#studio`
- System: `#camera`, `#r6`, `#animation`, `#movement`, `#stealth`, `#ui`, `#net`
