--!strict

export type RelicDef = {
	id: string,
	name: string,
	rarity: string,
	color: Color3,
	coinReward: number,
	weight: number,
}

local RelicConfig = {
	RELICS = {
		{ id = "rusty_spoon", name = "Ancient Spoon", rarity = "Common", color = Color3.fromRGB(190, 178, 158), coinReward = 25, weight = 30 },
		{ id = "clay_jar", name = "Cracked Amphora", rarity = "Common", color = Color3.fromRGB(205, 138, 86), coinReward = 35, weight = 28 },
		{ id = "desert_coin", name = "Old Nomad Coin", rarity = "Common", color = Color3.fromRGB(235, 200, 96), coinReward = 45, weight = 25 },
		{ id = "sand_fossil", name = "Trilobite Fossil", rarity = "Common", color = Color3.fromRGB(172, 165, 148), coinReward = 55, weight = 22 },

		{ id = "scarab_brooch", name = "Turquoise Scarab", rarity = "Rare", color = Color3.fromRGB(72, 224, 214), coinReward = 120, weight = 14 },
		{ id = "glass_flask", name = "Sun-Fused Flask", rarity = "Rare", color = Color3.fromRGB(115, 232, 255), coinReward = 150, weight = 12 },
		{ id = "bronze_compass", name = "Oasis Compass", rarity = "Rare", color = Color3.fromRGB(224, 156, 72), coinReward = 180, weight = 10 },

		{ id = "golden_ankh", name = "Golden Ankh", rarity = "Epic", color = Color3.fromRGB(255, 214, 64), coinReward = 400, weight = 6 },
		{ id = "obsidian_idol", name = "Obsidian Jackal", rarity = "Epic", color = Color3.fromRGB(165, 108, 255), coinReward = 520, weight = 5 },
		{ id = "royal_seal", name = "Pharaoh's Seal", rarity = "Epic", color = Color3.fromRGB(245, 96, 156), coinReward = 650, weight = 4 },

		{ id = "star_meteorite", name = "Sahara Starstone", rarity = "Mythic", color = Color3.fromRGB(255, 118, 255), coinReward = 1500, weight = 2 },
		{ id = "sun_crown", name = "Crown of Ra", rarity = "Mythic", color = Color3.fromRGB(255, 245, 128), coinReward = 2500, weight = 1 },
	} :: { RelicDef },
}

function RelicConfig.PickRandom(): RelicDef
	local total = 0
	for _, r in ipairs(RelicConfig.RELICS) do
		total += r.weight
	end
	local roll = math.random() * total
	local acc = 0
	for _, r in ipairs(RelicConfig.RELICS) do
		acc += r.weight
		if roll <= acc then
			return r
		end
	end
	return RelicConfig.RELICS[1]
end

return RelicConfig
