# PLAYBOOK: PLAN MODE
Goal: Align on scope, contracts, and past lessons before editing any code.
1. Run `python harness/mem.py find <1-3 topic keywords>` (skip only if trivial).
2. Read `src/shared/Contracts.luau`, `SPEC.md`, or `STUDIO_TAGS.md` ONLY as needed.
3. Reply in user's language with <=6 concise bullets:
   - Files to create/modify (`src/...`).
   - Any Shared Core touches (`Contracts.luau`, `GameConfig.luau`, `Boot`, `STUDIO_TAGS.md`) highlighted clearly.
   - New `Remotes` / `CollectionService` `Tags` (if any) and Server vs Client split.
   - Target Studio Zone (only if 3D MCP edits are planned).
   - 1-line note on any matching past lesson/bug found.
4. End by asking confirmation before writing code. Do NOT edit files yet.
