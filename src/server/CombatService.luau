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

-- Fraction of the step at which the swept bolt first enters an enemy hitbox.
-- A bolt that begins inside the hitbox enters at zero; nil means the segment
-- never reaches it, so a bolt only ever hits what it actually crosses.
function Combat.entryTime(origin: Vector3, travel: Vector3, center: Vector3, reach: number): number?
	local toCenter = center - origin
	local offset = toCenter:Dot(toCenter)
	if offset <= reach * reach then
		return 0
	end
	local length = travel:Dot(travel)
	if length <= 0 then
		return nil
	end
	local along = toCenter:Dot(travel)
	local discriminant = along * along - length * (offset - reach * reach)
	if discriminant < 0 then
		return nil
	end
	local entry = (along - math.sqrt(discriminant)) / length
	if entry < 0 or entry > 1 then
		return nil
	end
	return entry
end

local function fire(f: progression.Fighter, enemies: Enemies, time: number)
	local stats = if f.evolved then bolt.evolution.stats else bolt.levels[f.boltLevel]
	-- Rank in-range enemies once per volley. The first shots of a volley take
	-- distinct targets, then the volley cycles back through the same list, so
	-- Starfall and multi-shot ranks keep every shot against a lone enemy.
	local ranked: { horde.Enemy } = {}
	for _, enemy in enemies do
		if (enemy.pos - f.pos).Magnitude < bolt.range then
			table.insert(ranked, enemy)
		end
	end
	if #ranked == 0 then
		return
	end
	table.sort(ranked, function(a: horde.Enemy, b: horde.Enemy): boolean
		local distA, distB = (a.pos - f.pos).Magnitude, (b.pos - f.pos).Magnitude
		return if distA == distB then a.id < b.id else distA < distB
	end)
	f.nextShot = time + math.max(0.1, stats.cooldown / f.fireRate)
	for i = 1, stats.amount do
		local target = ranked[(i - 1) % #ranked + 1]
		local offset = target.pos - f.pos
		serial += 1
		shots[serial] = {
			pos = f.pos,
			velocity = (if offset.Magnitude > 0 then offset.Unit else Vector3.new(1, 0, 0)) * bolt.speed,
			damage = stats.damage * f.damage,
			remaining = bolt.range / bolt.speed,
			owner = f,
		}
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
		-- Sweep the full segment so fast projectiles cannot skip a target, and
		-- keep the earliest entry so a bolt cannot pass through the first enemy
		-- it touches to strike one behind it.
		local travel = shot.velocity * math.min(dt, shot.remaining)
		local first: horde.Enemy? = nil
		local best = math.huge
		for _, enemy in enemies do
			local entry = Combat.entryTime(shot.pos, travel, enemy.pos, radius + bolt.radius)
			if entry and entry < best then
				first, best = enemy, entry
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
