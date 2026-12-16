# RobloxVS

**RobloxVS** is a co-op **bullet heaven** for Roblox. It builds on the Vampire Survivors core loop: you move (auto-attacking weapons do the shooting), survive growing waves of enemies, collect XP gems, and pick upgrades on every level-up. On top of that it adds Rogue: Genesia-style flair: **Soul Cards** as level-up picks (including weapon evolutions), a branching **node map** between fights, and **heroes** with their own stats.

It's built with [Rojo](https://rojo.space/docs/v7/) and [Rokit](https://github.com/rojo-rbx/rokit): Luau lives in files on disk and syncs into Roblox Studio.

> **Branch note:** `main` currently holds the project scaffold. The playable Milestone 1 prototype is on the `milestone-1` branch, and the structure below describes that code.

## Toolchain

[Rokit](https://github.com/rojo-rbx/rokit) **1.2.0** installs the pinned tools from `rokit.toml`:

| Tool | Version | Purpose |
| --- | --- | --- |
| [Rojo](https://rojo.space/docs/v7/) | 7.7.1 | Syncs `src/` into Studio and builds place files |
| [StyLua](https://github.com/JohnnyMorganz/StyLua) | 2.7.0 | Luau formatter |
| [Selene](https://github.com/Kampfkarren/selene) | 0.33.0 | Luau linter (Roblox standard library) |

## Project structure

Rojo maps the folders into the DataModel through `default.project.json`:

```
RobloxVS/
├─ default.project.json     # Rojo project: maps src/ into the DataModel, declares Remotes
├─ rokit.toml               # Pinned tool versions
├─ selene.toml, stylua.toml # Linter / formatter config
├─ AGENTS.md                # Rules for coding agents (Codex)
├─ docs/m1-playtest.png     # Milestone 1 playtest screenshot (milestone-1 branch)
└─ src/
   ├─ shared/               # -> ReplicatedStorage.Shared
   │  └─ Config/
   │     ├─ Enemies.luau    # Lost Soul stats, wave sizes, snapshot rate
   │     ├─ Heroes.luau     # Hero stats (Wanderer)
   │     ├─ SoulCards.luau  # Level-up Soul Cards and rarities
   │     └─ Weapons.luau    # Soul Bolt levels + Starfall evolution, Orbiting Blades
   ├─ server/               # -> ServerScriptService.Server
   │  ├─ Main.server.luau   # Server bootstrap
   │  ├─ RunManager.luau    # Run loop: fixed-step simulation and enemy snapshots
   │  ├─ HordeService.luau  # Data-only enemy horde: spawning, waves, movement
   │  ├─ CombatService.luau # Weapons, projectiles, hit detection
   │  ├─ ProgressionService.luau # XP, levels, Soul Card offers, PickCard handling
   │  ├─ Arena.luau         # Builds the arena
   │  └─ DataService.luau   # Stub: saved player data (planned for M3)
   └─ client/               # -> StarterPlayer.StarterPlayerScripts.Client
      ├─ Main.client.luau   # Client bootstrap
      ├─ HordeRenderer.luau # Renders enemies, gems and projectiles from snapshots
      ├─ UIController.luau  # HUD and Soul Card picker
      └─ VFXController.luau # Damage number popups and effects
```

`ReplicatedStorage.Remotes` (declared in `default.project.json`):

| Remote | Direction / purpose |
| --- | --- |
| `SyncEnemies` | Server → clients: horde snapshots for rendering |
| `PickCard` | Client → server: the Soul Card a player chose (validated on the server) |
| `DamageNumbers` | Server → clients: damage popup events |
| `VoteNode` | Squad voting on the next node (node map, Milestone 2) |

## Getting started

```powershell
git clone https://github.com/jondmarien/RobloxVS.git
cd RobloxVS
rokit install
```

> Rokit is installed on the E: drive (`ROKIT_ROOT=E:\DevTools\rokit`). Keep that user environment variable set, otherwise Rokit falls back to `%USERPROFILE%\.rokit` on C:.

### Live sync with Studio

1. In a terminal in the project folder, run:
   ```powershell
   rojo serve
   ```
   It listens on `localhost:34872`, Rojo's default port (`default.project.json` sets no `servePort`).
2. Open the place in Roblox Studio.
3. Click the **Rojo** button in the **Plugins** tab, then **Connect**.
4. Edit files on disk. Changes sync into Studio.

If the Rojo plugin is missing, run `rojo plugin install` and restart Studio.

### Build a place file

```powershell
rojo build -o RobloxVS.rbxlx
```

### Lint and format

```powershell
selene src
stylua --check src   # check formatting
stylua src           # apply formatting
```

## Milestone status

| Milestone | Scope | Status |
| --- | --- | --- |
| M1 | Playable bullet heaven prototype | ✅ Done on branch `milestone-1` (not yet merged into `main`) |
| M2 | Node map + squad voting | 🚧 In progress (Codex) |
| M3 | Saved data + hub + co-op revives | Planned |
| M4 | Soul Shop + earn-only gacha | Planned |
| M5 | Dailies + streaks | Planned |
| M6 | Game passes (never selling power; needs Jon's approval) | Planned |

## Code rules

- **Server-authoritative:** the server owns game state (enemies, damage, XP, level-ups, rewards). The client renders, plays effects and sends requests.
- **Validate every RemoteEvent/RemoteFunction on the server:** argument types, ranges, rate limits, and whether the request is legal for that player's current state. Never trust the client.
- **`--!strict` Luau** in every file.
- Use the `task` library instead of `wait`/`spawn`/`delay`. Enemies are data-only (no Humanoids), simulated on the server and rendered on the client.

See [`AGENTS.md`](AGENTS.md) for the full rules.
