# AGENTS.md: Soul Harvest

Rules for Codex (and any other coding agent) working on this Roblox project for Jon.

## Toolchain

- Rojo project: `default.project.json` maps `src/` into the DataModel. Edit Luau on disk, not in Studio.
- Tool versions are pinned by Rokit (`rokit.toml`): `rojo`, `stylua`, `selene`. Run `rokit install` after cloning.
- Rokit lives on E: (`ROKIT_ROOT=E:\DevTools\rokit`). Never install tools, caches, or projects on C:.
- Live Studio work goes through Studio's MCP server (Roblox Studio plugin in Codex).
- Before big live-Studio changes, ask Jon to save a Studio version first.

## Code rules

- Every Luau file starts with `--!strict`.
- **Server-authoritative**: the server owns game state (enemies, damage, XP, level-ups, rewards, currency). The client only renders, plays effects, and sends input/requests.
- **Validate every RemoteEvent/RemoteFunction on the server**: check argument types, ranges, cooldowns/rate limits, and that the request is legal for that player's current state. Never trust the client.
- Use the `task` library (`task.wait`, `task.spawn`, `task.delay`, `task.defer`). Do not use `wait`, `spawn`, or `delay`.
- **No Humanoid enemies.** Enemies are data-only tables simulated on the server and rendered on the client with pooled `MeshPart`s.
- Use ModuleScripts with a clear split: `src/server` (services), `src/client` (controllers), `src/shared` (shared modules and `Config/` data).
- Tuning data (weapons, cards, enemies, heroes) lives in `src/shared/Config`, typed and frozen.
- DataStores: write with `UpdateAsync`, retry with backoff, and use session locking to prevent dupe/overwrite across servers. Handle `BindToClose`.
- Write StreamingEnabled-aware code: instances in Workspace may stream in/out; don't assume they're present on the client.
- Support PC, mobile, and console input and UI.
- Rojo file naming: `*.server.luau` = Script, `*.client.luau` = LocalScript, other `*.luau` = ModuleScript; `init*.luau` turns its folder into that script.

## Docs

- Check the live official Roblox docs (https://create.roblox.com/docs, Engine API reference) and recent DevForum announcements before using an API, service, or feature. Don't rely on memory. Use replacements for deprecated APIs.

## Checks before finishing

```powershell
rojo build -o build-check.rbxl   # then delete build-check.rbxl
selene src
stylua --check src
```

## Never without Jon's explicit OK

- Publishing a place or uploading to Roblox.
- Changing monetization (game passes, developer products, prices) or spending Robux.
- Open Cloud writes.
- Merging pull requests (Jon merges).
