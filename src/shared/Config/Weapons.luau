--!strict
export type Level = { damage: number, cooldown: number, amount: number }

local function rank(damage: number, cooldown: number, amount: number): Level
	return table.freeze({ damage = damage, cooldown = cooldown, amount = amount })
end

return table.freeze({
	SoulBolt = table.freeze({
		speed = 68,
		range = 25,
		radius = 0.65,
		levels = table.freeze({
			rank(12, 0.78, 1),
			rank(16, 0.7, 1),
			rank(18, 0.65, 2),
			rank(22, 0.6, 2),
			rank(26, 0.55, 2),
		}),
		evolution = table.freeze({
			id = "Starfall",
			requiredCard = "Haste",
			stats = rank(34, 0.65, 4),
		}),
	}),
	OrbitingBlades = table.freeze({
		damage = 14,
		cooldown = 0.34,
		amount = 2,
		radius = 6,
		hitRadius = 1.3,
		angularSpeed = 3.6,
	}),
})
