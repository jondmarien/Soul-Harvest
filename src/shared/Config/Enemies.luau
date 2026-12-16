--!strict
export type Enemy = {
	maxHealth: number,
	moveSpeed: number,
	radius: number,
	contactDamage: number,
	contactCooldown: number,
	xpValue: number,
}

local soul: Enemy = {
	maxHealth = 20,
	moveSpeed = 7,
	radius = 1.65,
	contactDamage = 9,
	contactCooldown = 0.85,
	xpValue = 1,
}

return table.freeze({
	LostSoul = table.freeze(soul),
	waveInterval = 2.6,
	waveSize = 6,
	extraPerMinute = 9,
	healthPerMinute = 19,
	speedPerMinute = 1.2,
	maxSpeed = 18,
	spawnDistance = 36,
	maxEnemies = 175,
	snapshotHz = 15,
})
