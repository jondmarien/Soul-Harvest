--!strict
local storage = game:GetService("ReplicatedStorage")
local weapons = require(storage.Shared.Config.Weapons)
local radius = require(storage.Shared.Config.Enemies).LostSoul.radius
local horde = require(script.Parent.HordeService)
local progression = require(script.Parent.ProgressionService)
local blades, bolt = weapons.OrbitingBlades, weapons.SoulBolt
local Combat = {}

type Shot = { pos: Vector3, velocity: Vector3, damage: number, remaining: number, owner: progression.Fighter }
type Enemies = { [number]: horde.Enemy }
local shots: { [number]: Shot } = {}
local serial = 0
local hits: { Vector3 } = {}

local function strike(enemy: horde.Enemy, amount: number)
	local damage = math.round(amount)
	horde.hit(enemy, damage)
	table.insert(hits, Vector3.new(enemy.pos.X, damage, enemy.pos.Z))
end

local function fire(f: progression.Fighter, enemies: Enemies, time: number)
	local stats = if f.evolved then bolt.evolution.stats else bolt.levels[f.boltLevel]
	local targeted: { [number]: boolean } = {}
	for _ = 1, stats.amount do
		local target: horde.Enemy? = nil
		local best = bolt.range
		for id, enemy in enemies do
			local dist = (enemy.pos - f.pos).Magnitude
			if dist < best and not targeted[id] then
				target, best = enemy, dist
			end
		end
		if not target then
			break
		end
		targeted[target.id] = true
		serial += 1
		local dir = if best > 0 then (target.pos - f.pos).Unit else Vector3.new(1, 0, 0)
		shots[serial] = {
			pos = f.pos,
			velocity = dir * bolt.speed,
			damage = stats.damage * f.damage,
			remaining = bolt.range / bolt.speed,
			owner = f,
		}
		f.nextShot = time + math.max(0.1, stats.cooldown / f.fireRate)
	end
end

local function orbit(f: progression.Fighter, enemies: Enemies, time: number)
	for i = 1, blades.amount do
		local angle = time * blades.angularSpeed + i * math.pi * 2 / blades.amount
		local pos = f.pos + Vector3.new(math.cos(angle), 0, math.sin(angle)) * blades.radius
		for _, enemy in enemies do
			if
				time >= (enemy.bladeReady[f.player] or 0)
				and (enemy.pos - pos).Magnitude <= radius + blades.hitRadius
			then
				enemy.bladeReady[f.player] = time + blades.cooldown
				strike(enemy, blades.damage * f.damage)
			end
		end
	end
end

function Combat.step(active: { progression.Fighter }, enemies: Enemies, time: number, dt: number)
	for _, f in active do
		if f.body.Health <= 0 then
			continue
		end
		orbit(f, enemies, time)
		if time >= f.nextShot then
			fire(f, enemies, time)
		end
	end
	for id, shot in shots do
		if shot.owner.body.Health <= 0 then
			shots[id] = nil
			continue
		end
		-- Sweep the full segment so fast projectiles cannot skip a target.
		local travel = shot.velocity * math.min(dt, shot.remaining)
		local first: horde.Enemy? = nil
		local best = math.huge
		for _, enemy in enemies do
			local offset = enemy.pos - shot.pos
			local t = math.clamp(offset:Dot(travel) / travel:Dot(travel), 0, 1)
			if t < best and (offset - travel * t).Magnitude <= radius + bolt.radius then
				first, best = enemy, t
			end
		end
		shot.pos += travel
		shot.remaining -= dt
		if first then
			strike(first, shot.damage)
		end
		if first or shot.remaining <= 0 then
			shots[id] = nil
		end
	end
end

function Combat.snapshot(): { Vector3 }
	if #hits > 0 then
		storage.Remotes.DamageNumbers:FireAllClients(hits)
		table.clear(hits)
	end
	local packed = {}
	for id, shot in shots do
		table.insert(packed, Vector3.new(shot.pos.X, if shot.owner.evolved then -id else id, shot.pos.Z))
	end
	return packed
end

function Combat.reset()
	table.clear(shots)
	table.clear(hits)
end

return Combat
