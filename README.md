# RobloxVS

A Vampire Survivors-style bullet heaven for Roblox, built with [Rojo](https://rojo.space/docs/v7/) and [Rokit](https://github.com/rojo-rbx/rokit).

## Layout

| Path | Roblox location | Contents |
| --- | --- | --- |
| `src/shared` | `ReplicatedStorage.Shared` | Shared modules; `Config/` holds typed data (Weapons, SoulCards, Enemies, Heroes) |
| *(project file)* | `ReplicatedStorage.Remotes` | `RemoteEvent`s: SyncEnemies, PickCard, VoteNode, DamageNumbers |
| `src/server` | `ServerScriptService.Server` | `Main.server.luau` bootstrap + server services |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` | `Main.client.luau` bootstrap + client controllers |

## Setup

Tool versions are pinned in `rokit.toml`. From the project folder:

```powershell
rokit install
```

> Rokit is installed on the E: drive (`ROKIT_ROOT=E:\DevTools\rokit`). Keep that user environment variable set, otherwise Rokit falls back to `%USERPROFILE%\.rokit` on C:.

## Live sync with Studio

1. In a terminal in this folder, run:
   ```powershell
   rojo serve
   ```
2. Open the place in Roblox Studio.
3. Click the **Rojo** button in the Plugins tab, then **Connect** (default `localhost:34872`).
4. Edit files on disk; changes sync into Studio.

If the Rojo plugin is missing, run `rojo plugin install` and restart Studio.

## Build a place file

```powershell
rojo build -o RobloxVS.rbxlx
```

## Lint and format

```powershell
selene src
stylua --check src   # or `stylua src` to format
```
