# Soul Harvest

![Soul Harvest playtest: the Wanderer in the arena at level 8, enemies closing in while Starfall bolts and orbiting blades fly, with the health and XP HUD along the top](docs/m1-playtest.png)

**Soul Harvest** is a co-op **bullet heaven** for Roblox. It builds on the Vampire Survivors core loop: you move (auto-attacking weapons do the shooting), survive growing waves of enemies, collect XP gems, and pick upgrades on every level-up. On top of that it adds Rogue: Genesia-style flair: **Soul Cards** as level-up picks (including weapon evolutions), a branching **node map** between fights, and **heroes** with their own stats.

It's built with [Rojo](https://rojo.space/docs/v7/) and [Rokit](https://github.com/rojo-rbx/rokit): Luau lives in files on disk and syncs into Roblox Studio.

> **Branch note:** `main` holds Milestones 1 and 2. Milestone 2 added seeded six-stage runs, the node map, squad voting, gold, shops, events and boss results; the structure below describes that code.

## Toolchain

[Rokit](https://github.com/rojo-rbx/rokit) installs the pinned tools from `rokit.toml`:

| Tool | Version | Purpose |
| --- | --- | --- |
| [Rojo](https://rojo.space/docs/v7/) | 7.7.1 | Syncs `src/` into Studio and builds place files |
| [StyLua](https://github.com/JohnnyMorganz/StyLua) | 2.7.0 | Luau formatter |
| [Selene](https://github.com/Kampfkarren/selene) | 0.33.0 | Luau linter (Roblox standard library) |

The headless test runner additionally needs [Lune](https://lune-org.github.io/docs) (`lune` on `PATH`); it is not yet pinned in `rokit.toml`.

## Project structure

Rojo maps the folders into the DataModel through `default.project.json`:

```
RobloxVS/
├─ default.project.json     # Rojo project: maps src/ into the DataModel, declares Remotes
├─ rokit.toml               # Pinned tool versions
├─ selene.toml, stylua.toml # Linter / formatter config
├─ AGENTS.md                # Rules for coding agents
├─ docs/m1-playtest.png     # Milestone 1 playtest screenshot
├─ docs/m2-playtest.png     # Milestone 2 playtest screenshot
└─ src/
   ├─ shared/               # -> ReplicatedStorage.Shared
   │  ├─ Types.luau         # Shared types: node map, run state, results, shop state
   │  ├─ NodeMap.luau       # Seeded six-stage map generation and validation
   │  ├─ VoteTally.luau     # Pure squad vote tallying
   │  └─ Config/
   │     ├─ Enemies.luau    # Lost Soul stats, wave sizes, snapshot rate
   │     ├─ Heroes.luau     # Hero stats (Wanderer)
   │     ├─ Weapons.luau    # Soul Bolt levels + Starfall evolution, Orbiting Blades
   │     ├─ SoulCards.luau  # Level-up Soul Cards and rarities
   │     ├─ Nodes.luau      # Node kind labels and icons
   │     └─ Run.luau        # Stage/shop/vote timing, gold rates, shop catalog, boss
   ├─ server/               # -> ServerScriptService.Server
   │  ├─ Main.server.luau   # Server bootstrap
   │  ├─ RunManager.luau    # Run loop: fixed-step simulation, phase machine, remote validation
   │  ├─ HordeService.luau  # Data-only enemies: spawning, waves, movement, elite/boss spawns
   │  ├─ CombatService.luau # Weapons, swept projectile hit detection, damage
   │  ├─ ProgressionService.luau # XP, levels, gem pool, Soul Card offers, PickCard handling
   │  ├─ MovementGuard.luau # Server-validated player positions for gameplay
   │  ├─ NodeMapService.luau # Current route through the node map
   │  ├─ VoteService.luau   # Squad voting between stages
   │  ├─ ShopService.luau   # Shop offers, purchases, ready-up
   │  ├─ EventService.luau  # Mystery-node events
   │  ├─ BossService.luau   # Boss fight pacing and countdown
   │  ├─ Arena.luau         # Builds the arena
   │  └─ DataService.luau   # Stub: saved player data (planned for M3)
   ├─ client/               # -> StarterPlayer.StarterPlayerScripts.Client
   │  ├─ Main.client.luau   # Client bootstrap
   │  ├─ HordeRenderer.luau # Renders enemies, gems, coins and projectiles from snapshots
   │  ├─ UIController.luau  # HUD, Soul Card picker and shared UI helpers
   │  ├─ NodeMapUI.luau     # Node map and squad vote screen
   │  ├─ ShopUI.luau        # Shop screen
   │  ├─ ResultsUI.luau     # Victory/defeat screen
   │  └─ VFXController.luau # Damage number popups and effects
   └─ tests/                # -> ServerStorage.Tests (server-only, never replicated)
      ├─ run.luau           # Headless Lune runner for the specs in this folder
      └─ *.spec.luau        # NodeMap, VoteTally, CarryState, Combat, MovementGuard, Progression
```

`ReplicatedStorage.Remotes` (declared in `default.project.json`):

| Remote | Direction / purpose |
| --- | --- |
| `SyncEnemies` | Server → clients: horde, gem, projectile and player-center snapshots |
| `PickCard` | Server → clients: HUD and Soul Card offers; client → server: the picked card |
| `VoteNode` | Server → clients: vote state; client → server: a vote for the next node |
| `RunState` | Server → clients: phase, stage, timer, gold, health, boss state |
| `ShopState` | Server → clients: shop offers, prices, remaining stock, ready list |
| `ShopBuy` | Client → server: buy a shop item for the current visit |
| `ShopReady` | Client → server: mark yourself ready to leave the shop |
| `RunResults` | Server → clients: the end-of-run results payload |
| `ResultsReturn` | Client → server: restart from the results screen |
| `DamageNumbers` | Server → clients: damage popup events |

Every client-originated remote is validated in `RunManager.handle` for argument types, ranges, a per-remote rate limit, and whether the request is legal for that player's current phase.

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

### Tests

The specs in `src/tests` are plain Roblox modules that `require` through `game:GetService(...)`. `src/tests/run.luau` builds the small slice of the Roblox global surface they need on top of Lune, so they run headlessly without Studio:

```powershell
lune run src/tests/run.luau          # every spec
lune run src/tests/run.luau Combat   # only specs whose name matches
```

It exits non-zero on any failure. Only pure modules are covered; nothing that needs a live DataModel is loaded.

## Milestone status

| Milestone | Scope | Status |
| --- | --- | --- |
| M1 | Playable bullet heaven prototype | ✅ Done, merged into `main` |
| M2 | Seeded six-stage runs, node map, squad voting, gold, shops, events, boss results | ✅ Done, merged into `main` |
| M3 | Saved data + hub + co-op revives | Planned |
| M4 | Soul Shop + earn-only gacha | Planned |
| M5 | Dailies + streaks | Planned |
| M6 | Game passes (never selling power; needs Jon's approval) | Planned |

## Code rules

- **Server-authoritative:** the server owns game state (enemies, damage, XP, level-ups, rewards, gold, shop stock). The client renders, plays effects and sends requests.
- **Validate every RemoteEvent/RemoteFunction on the server:** argument types, ranges, rate limits, and whether the request is legal for that player's current state. Never trust the client.
- **Player positions are claims, not facts.** Characters are client-owned, so gameplay reads the server-accepted position from `MovementGuard` rather than the raw `HumanoidRootPart`.
- **`--!strict` Luau** in every file.
- Use the `task` library instead of `wait`/`spawn`/`delay`. Enemies are data-only (no Humanoids), simulated on the server and rendered on the client.
- Tuning data lives in `src/shared/Config`, typed and frozen.

See [`AGENTS.md`](AGENTS.md) for the full rules.
