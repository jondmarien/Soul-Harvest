--!strict
-- Playable hero definitions (base stats + starting weapon).

local Weapons = require(script.Parent.Weapons)

export type HeroId = "Wanderer"

export type HeroDefinition = {
	id: HeroId,
	displayName: string,
	maxHealth: number,
	moveSpeed: number, -- studs per second
	startingWeapon: Weapons.WeaponId,
	passiveDescription: string,
}

local Heroes: { [HeroId]: HeroDefinition } = {
	Wanderer = {
		id = "Wanderer",
		displayName = "Wanderer",
		maxHealth = 100,
		moveSpeed = 16,
		startingWeapon = "SoulBolt",
		passiveDescription = "No passive yet.",
	},
}

-- TODO: add more heroes, rarities, and unlock/gacha data (no monetization without Jon's OK).

return table.freeze(Heroes)
