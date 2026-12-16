--!strict
export type Rarity = "Common" | "Rare" | "Heroic" | "Evolution"
export type Card = {
	name: string,
	rarity: Rarity,
	description: string,
	damage: number?,
	speed: number?,
	pickup: number?,
	fireRate: number?,
	health: number?,
}

local cards: { [string]: Card } = {
	Haste = {
		name = "Haste",
		rarity = "Common",
		description = "+20% fire rate\nUnlocks Starfall at Bolt Lv 5",
		fireRate = 1.2,
	},
	SoulMagnet = { name = "Soul Magnet", rarity = "Common", description = "+35% gem pickup radius", pickup = 1.35 },
	SharpenedEdge = { name = "Keen Edge", rarity = "Rare", description = "+25% damage to all attacks", damage = 1.25 },
	Vitality = { name = "Vitality", rarity = "Rare", description = "+30 max HP\nHeal 30 HP", health = 30 },
	BloodPact = {
		name = "Blood Pact",
		rarity = "Heroic",
		description = "+60% damage\n-20% move speed",
		damage = 1.6,
		speed = 0.8,
	},
	Overdrive = {
		name = "Overdrive",
		rarity = "Heroic",
		description = "+65% fire rate\n-25% gem pickup radius",
		fireRate = 1.65,
		pickup = 0.75,
	},
	Starfall = { name = "Starfall", rarity = "Evolution", description = "Evolve Soul Bolt\nFire four empowered bolts" },
}

for _, card in cards do
	table.freeze(card)
end
return table.freeze(cards)
