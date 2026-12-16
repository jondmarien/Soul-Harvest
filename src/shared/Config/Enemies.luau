--!strict
-- Enemy definitions. Enemies are plain data on the server (no Humanoids);
-- the client renders them with pooled MeshParts.

export type EnemyId = "LostSoul"

export type EnemyDefinition = {
	id: EnemyId,
	displayName: string,
	maxHealth: number,
	moveSpeed: number, -- studs per second
	contactDamage: number,
	xpValue: number,
	radius: number, -- collision radius in studs
	meshId: string?, -- TODO: set art asset ids
}

local Enemies: { [EnemyId]: EnemyDefinition } = {
	LostSoul = {
		id = "LostSoul",
		displayName = "Lost Soul",
		maxHealth = 20,
		moveSpeed = 8,
		contactDamage = 5,
		xpValue = 1,
		radius = 2,
		meshId = nil,
	},
}

-- TODO: add enemy roster, elites/bosses, and per-minute spawn tables.

return table.freeze(Enemies)
