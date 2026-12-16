--!strict
-- Weapon definitions (data only). Tuning lives here so balance changes don't touch code.

export type WeaponId = "SoulBolt" | "OrbitingBlades"

export type WeaponBehavior = "Projectile" | "Orbit"

export type WeaponLevel = {
	damage: number,
	cooldown: number, -- seconds between activations
	amount: number, -- projectiles / blades spawned per activation
	area: number, -- size or orbit radius multiplier
}

export type WeaponDefinition = {
	id: WeaponId,
	displayName: string,
	behavior: WeaponBehavior,
	maxLevel: number,
	levels: { WeaponLevel }, -- index = weapon level
	evolutionId: string?, -- TODO: link to evolved weapon once evolutions exist
}

local Weapons: { [WeaponId]: WeaponDefinition } = {
	SoulBolt = {
		id = "SoulBolt",
		displayName = "Soul Bolt",
		behavior = "Projectile",
		maxLevel = 5,
		levels = {
			{ damage = 10, cooldown = 1.0, amount = 1, area = 1 },
			{ damage = 12, cooldown = 0.9, amount = 1, area = 1 },
			{ damage = 12, cooldown = 0.9, amount = 2, area = 1 },
			{ damage = 15, cooldown = 0.8, amount = 2, area = 1.1 },
			{ damage = 18, cooldown = 0.7, amount = 3, area = 1.2 },
		},
		evolutionId = nil,
	},
	OrbitingBlades = {
		id = "OrbitingBlades",
		displayName = "Orbiting Blades",
		behavior = "Orbit",
		maxLevel = 5,
		levels = {
			{ damage = 6, cooldown = 0.5, amount = 2, area = 1 },
			{ damage = 7, cooldown = 0.5, amount = 2, area = 1.1 },
			{ damage = 7, cooldown = 0.45, amount = 3, area = 1.1 },
			{ damage = 9, cooldown = 0.45, amount = 3, area = 1.2 },
			{ damage = 11, cooldown = 0.4, amount = 4, area = 1.3 },
		},
		evolutionId = nil,
	},
}

-- TODO: add the rest of the weapon roster and evolution recipes.

return table.freeze(Weapons)
