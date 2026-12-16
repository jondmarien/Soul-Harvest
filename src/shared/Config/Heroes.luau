--!strict
export type Hero = {
	maxHealth: number,
	moveSpeed: number,
	pickupRadius: number,
	magnetSpeed: number,
	firstLevelXP: number,
	xpGrowth: number,
	choiceShield: number,
}

local wanderer: Hero = {
	maxHealth = 100,
	moveSpeed = 16,
	pickupRadius = 18,
	magnetSpeed = 42,
	firstLevelXP = 4,
	xpGrowth = 4,
	choiceShield = 8,
}

return table.freeze({ Wanderer = table.freeze(wanderer) })
