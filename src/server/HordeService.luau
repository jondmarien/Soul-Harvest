--!strict
local config = require(game:GetService("ReplicatedStorage").Shared.Config.Enemies)
local run = require(game:GetService("ReplicatedStorage").Shared.Config.Run)
local soul = config.LostSoul
local arena = require(script.Parent.Arena)
local progression = require(script.Parent.ProgressionService)

export type Enemy = {
	id: number,
	pos: Vector3,
	hp: number,
	speed: number,
	radius: number,
	damage: number,
	kind: string,
	bladeReady: { [Player]: number },
}

local Horde = {}
local enemies: { [number]: Enemy } = {}
local count, serial, nextWave = 0, 0, 0
local rng = Random.new()
local limit = arena.halfSize - soul.radius

function Horde.special(kind: string, pos: Vector3, hp: number, speed: number, radius: number, damage: number): Enemy
	serial += 1
	count += 1
	local enemy: Enemy = {
		id = serial,
		kind = kind,
		pos = pos,
		hp = hp,
		speed = speed,
		radius = radius,
		damage = damage,
		bladeReady = {},
	}
	enemies[serial] = enemy
	return enemy
end

function Horde.elite(center: Vector3, time: number)
	local e = run.elite
	local minutes = time / 60
	local pos = center + Vector3.new(if center.X > 0 then -30 else 30, 0, 0)
	Horde.special(
		"Elite",
		pos,
		(soul.maxHealth + math.floor(minutes * config.healthPerMinute)) * e.hp,
		math.min(config.maxSpeed, soul.moveSpeed + minutes * config.speedPerMinute) * e.speed,
		soul.radius * e.radius,
		soul.contactDamage * e.damage
	)
end
local function wave(active: { progression.Fighter }, time: number, scale: number)
	local minutes = time / 60
	local amount = math.floor((config.waveSize + minutes * config.extraPerMinute) * math.sqrt(#active) * scale)
	local phase = rng:NextNumber(0, math.pi * 2)
	for i = 1, math.min(amount, config.maxEnemies - count) do
		local center = active[rng:NextInteger(1, #active)].pos
		local angle = phase + math.pi * 2 * i / amount
		local x, z = math.cos(angle), math.sin(angle)
		local distance = config.spawnDistance * rng:NextNumber(0.85, 1.15)
		-- Reflect spawns near a wall instead of clamping them onto the player.
		if math.abs(center.X + x * distance) > limit then
			x = -x
		end
		if math.abs(center.Z + z * distance) > limit then
			z = -z
		end
		serial += 1
		count += 1
		enemies[serial] = {
			id = serial,
			kind = "Normal",
			radius = soul.radius,
			damage = soul.contactDamage,
			pos = center + Vector3.new(x, 0, z) * distance,
			hp = soul.maxHealth + math.floor(minutes * config.healthPerMinute),
			speed = math.min(config.maxSpeed, soul.moveSpeed + minutes * config.speedPerMinute)
				* rng:NextNumber(0.9, 1.05),
			bladeReady = {},
		}
	end
	nextWave = time + config.waveInterval
end

function Horde.step(active: { progression.Fighter }, time: number, dt: number, boss: boolean): { [number]: Enemy }
	if time >= nextWave then
		wave(active, time, if boss then run.boss.waves else 1)
	end
	for _, enemy in enemies do
		local nearest, best = active[1], math.huge
		for _, f in active do
			local distance = (f.pos - enemy.pos).Magnitude
			if distance < best and f.body.Health > 0 then
				nearest, best = f, distance
			end
		end
		if best == math.huge then
			break
		end
		if best > 0 then
			enemy.pos += (nearest.pos - enemy.pos) * math.min(1, enemy.speed * dt / best)
		end
		if best <= enemy.radius + 1.25 and time >= nearest.safeUntil then
			nearest.body:TakeDamage(enemy.damage)
			nearest.safeUntil = time + soul.contactCooldown
		end
	end
	return enemies
end

function Horde.hit(enemy: Enemy, damage: number)
	enemy.hp -= damage
	if enemy.hp <= 0 then
		enemies[enemy.id] = nil
		count -= 1
		local gold = if enemy.kind == "Boss"
			then run.gold.boss
			elseif enemy.kind == "Elite" then run.gold.elite
			elseif rng:NextNumber() < run.gold.chance then run.gold.normal
			else 0
		progression.drop(enemy.pos, if enemy.kind == "Elite" then run.elite.xp else soul.xpValue, gold)
	end
end

function Horde.snapshot(): { Vector3 }
	local packed = {}
	for id, enemy in enemies do
		table.insert(
			packed,
			Vector3.new(
				enemy.pos.X,
				if enemy.kind == "Elite" then -id elseif enemy.kind == "Boss" then 0 else id,
				enemy.pos.Z
			)
		)
	end
	return packed
end

function Horde.reset()
	table.clear(enemies)
	count, nextWave = 0, 0
end

return Horde
