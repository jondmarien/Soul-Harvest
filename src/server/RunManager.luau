--!strict
local players = game:GetService("Players")
local storage = game:GetService("ReplicatedStorage")
local runService = game:GetService("RunService")
local horde = require(script.Parent.HordeService)
local combat = require(script.Parent.CombatService)
local progression = require(script.Parent.ProgressionService)
local movement = require(script.Parent.MovementGuard)
local arena = require(script.Parent.Arena)
local snapshotHz = require(storage.Shared.Config.Enemies).snapshotHz

local RunManager = {}
local step = 1 / 30
local elapsed, nextSync, nextHUD = 0, 0, 0

local function simulate()
	local active: { progression.Fighter } = {}
	for _, player in players:GetPlayers() do
		local character = player.Character
		local body = character and character:FindFirstChildOfClass("Humanoid")
		local root = body and body.RootPart
		if body and root and body.Health > 0 and player.Presence == Enum.PlayerPresence.Connected then
			-- The character is unanchored and client-owned, so the position it reports
			-- is only a claim. Everything downstream (gem pickups, enemy contact, the
			-- HUD) reads the server-accepted position instead of the raw one.
			local p = root.Position
			local pos = movement.accept(player, body, Vector3.new(p.X, 0, p.Z), step, body.WalkSpeed)
			table.insert(active, progression.track(player, body, pos, elapsed))
		elseif not body or body.Health <= 0 then
			progression.remove(player)
			movement.forget(player)
		end
	end
	if #active == 0 then
		if elapsed > 0 then
			elapsed, nextSync, nextHUD = 0, 0, 0
			horde.reset()
			combat.reset()
			progression.reset()
			movement.reset()
			storage.Remotes.SyncEnemies:FireAllClients(0, {}, {}, {}, {})
		end
		return
	end
	elapsed += step
	local enemies = horde.step(active, elapsed, step)
	combat.step(active, enemies, elapsed, step)
	progression.step(active, elapsed, step)
	if elapsed >= nextHUD then
		nextHUD += 0.2
		for _, f in active do
			progression.sendHUD(f, elapsed)
		end
	end
	if elapsed >= nextSync then
		nextSync += 1 / snapshotHz
		local centers = {}
		for _, f in active do
			table.insert(centers, f.pos)
		end
		-- Each XZ point carries its stable entity ID in the unused Y lane.
		storage.Remotes.SyncEnemies:FireAllClients(
			elapsed,
			horde.snapshot(),
			progression.snapshot(),
			combat.snapshot(),
			centers
		)
	end
end

function RunManager.init()
	arena.build()
	players.PlayerRemoving:Connect(progression.remove)
	local accumulated = 0
	runService.Heartbeat:Connect(function(dt)
		accumulated += math.min(dt, 0.25)
		while accumulated >= step do
			accumulated -= step
			simulate()
		end
	end)
end

return RunManager
