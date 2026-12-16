--!strict
-- Soul Cards (Rogue: Genesia style passive picks offered on level-up).

export type SoulCardRarity = "Common" | "Rare" | "Heroic"

export type SoulCardId = "SwiftSoul" | "SharpenedEdge" | "SoulMagnet"

export type StatModifier = {
	stat: string, -- e.g. "moveSpeed", "damage", "pickupRadius"
	multiplier: number?, -- e.g. 1.1 = +10%
	additive: number?,
}

export type SoulCardDefinition = {
	id: SoulCardId,
	displayName: string,
	description: string,
	rarity: SoulCardRarity,
	maxStacks: number,
	modifiers: { StatModifier },
}

local SoulCards: { [SoulCardId]: SoulCardDefinition } = {
	SwiftSoul = {
		id = "SwiftSoul",
		displayName = "Swift Soul",
		description = "+8% movement speed per stack.",
		rarity = "Common",
		maxStacks = 5,
		modifiers = { { stat = "moveSpeed", multiplier = 1.08 } },
	},
	SharpenedEdge = {
		id = "SharpenedEdge",
		displayName = "Sharpened Edge",
		description = "+12% weapon damage per stack.",
		rarity = "Rare",
		maxStacks = 5,
		modifiers = { { stat = "damage", multiplier = 1.12 } },
	},
	SoulMagnet = {
		id = "SoulMagnet",
		displayName = "Soul Magnet",
		description = "+30% XP gem pickup radius per stack.",
		rarity = "Heroic",
		maxStacks = 3,
		modifiers = { { stat = "pickupRadius", multiplier = 1.3 } },
	},
}

-- TODO: add more cards, rarity weights for the 3-card draw, and card synergies.

return table.freeze(SoulCards)
