--!strict
local config = require(game:GetService("ReplicatedStorage").Shared.Config.Run).boss
local horde = require(script.Parent.HordeService)
local progression = require(script.Parent.ProgressionService)
local Boss = {}
local enemy: horde.Enemy? = nil
local nextBurst = 0

function Boss.start(active: { progression.Fighter }, now: number)
	local p = active[1].pos
	local pos = p + Vector3.new(0, 0, if p.Z > 0 then -30 else 30)
	enemy = horde.special(
		"Boss",
		pos,
		config.hp * (1 + config.perPlayer * (#active - 1)),
		config.speed,
		config.radius,
		config.damage
	)
	nextBurst = now + config.interval
end

function Boss.health(): number
	local boss = enemy
	return if boss then math.max(0, boss.hp) else 0
end
function Boss.countdown(now: number): number
	return math.max(0, nextBurst - now)
end
function Boss.step(active: { progression.Fighter }, now: number, time: number)
	local boss = enemy
	if not boss or boss.hp <= 0 or now < nextBurst then
		return
	end
	nextBurst += config.interval
	for _, f in active do
		if (boss.pos - f.pos).Magnitude <= config.range and not (#f.offer > 0 and time < f.safeUntil) then
			f.body:TakeDamage(config.burst)
		end
	end
end
return Boss
