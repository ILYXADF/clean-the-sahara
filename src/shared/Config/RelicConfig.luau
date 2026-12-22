--!strict

export type RelicBonuses = {
	carryPct: number?,
	sellPct: number?,
	smeltPct: number?,
	scoopPct: number?,
	walkSpeedPct: number?,
	heatResistPct: number?,
}

export type RelicDef = {
	id: string,
	name: string,
	rarity: string,
	color: Color3,
	coinReward: number,
	weight: number,
	bonusDesc: string,
	bonuses: RelicBonuses,
}

local RelicConfig = {
	COIN_SLOT_COSTS = { 250, 1200, 5000 },

	RELICS = {
		{
			id = "rusty_spoon",
			name = "Ancient Spoon",
			rarity = "Common",
			color = Color3.fromRGB(190, 178, 158),
			coinReward = 25,
			weight = 30,
			bonusDesc = "+5% Carry Capacity",
			bonuses = { carryPct = 0.05 },
		},
		{
			id = "clay_jar",
			name = "Cracked Amphora",
			rarity = "Common",
			color = Color3.fromRGB(205, 138, 86),
			coinReward = 35,
			weight = 28,
			bonusDesc = "+5% Glass Sell Money",
			bonuses = { sellPct = 0.05 },
		},
		{
			id = "desert_coin",
			name = "Old Nomad Coin",
			rarity = "Common",
			color = Color3.fromRGB(235, 200, 96),
			coinReward = 45,
			weight = 25,
			bonusDesc = "+7% Glass Sell Money",
			bonuses = { sellPct = 0.07 },
		},
		{
			id = "sand_fossil",
			name = "Trilobite Fossil",
			rarity = "Common",
			color = Color3.fromRGB(172, 165, 148),
			coinReward = 55,
			weight = 22,
			bonusDesc = "+6% Scoop Power",
			bonuses = { scoopPct = 0.06 },
		},
		{
			id = "scarab_brooch",
			name = "Turquoise Scarab",
			rarity = "Rare",
			color = Color3.fromRGB(72, 224, 214),
			coinReward = 120,
			weight = 14,
			bonusDesc = "+10% Carry, +8% Heat Resist",
			bonuses = { carryPct = 0.10, heatResistPct = 0.08 },
		},
		{
			id = "glass_flask",
			name = "Sun-Fused Flask",
			rarity = "Rare",
			color = Color3.fromRGB(115, 232, 255),
			coinReward = 150,
			weight = 12,
			bonusDesc = "+10% Smelt Speed, +6% Glass Sell",
			bonuses = { smeltPct = 0.10, sellPct = 0.06 },
		},
		{
			id = "bronze_compass",
			name = "Oasis Compass",
			rarity = "Rare",
			color = Color3.fromRGB(224, 156, 72),
			coinReward = 180,
			weight = 10,
			bonusDesc = "+12% Walk Speed, +8% Heat Resist",
			bonuses = { walkSpeedPct = 0.12, heatResistPct = 0.08 },
		},
		{
			id = "golden_ankh",
			name = "Golden Ankh",
			rarity = "Epic",
			color = Color3.fromRGB(255, 214, 64),
			coinReward = 400,
			weight = 6,
			bonusDesc = "+15% Glass Sell, +10% Carry",
			bonuses = { sellPct = 0.15, carryPct = 0.10 },
		},
		{
			id = "obsidian_idol",
			name = "Obsidian Jackal",
			rarity = "Epic",
			color = Color3.fromRGB(165, 108, 255),
			coinReward = 520,
			weight = 5,
			bonusDesc = "+15% Scoop Power, +10% Smelt",
			bonuses = { scoopPct = 0.15, smeltPct = 0.10 },
		},
		{
			id = "royal_seal",
			name = "Pharaoh's Seal",
			rarity = "Epic",
			color = Color3.fromRGB(245, 96, 156),
			coinReward = 650,
			weight = 4,
			bonusDesc = "+18% Glass Sell, +12% Smelt",
			bonuses = { sellPct = 0.18, smeltPct = 0.12 },
		},
		{
			id = "star_meteorite",
			name = "Sahara Starstone",
			rarity = "Mythic",
			color = Color3.fromRGB(255, 118, 255),
			coinReward = 1500,
			weight = 2,
			bonusDesc = "+25% Carry, +20% Scoop, +15% Smelt",
			bonuses = { carryPct = 0.25, scoopPct = 0.20, smeltPct = 0.15 },
		},
		{
			id = "sun_crown",
			name = "Crown of Ra",
			rarity = "Mythic",
			color = Color3.fromRGB(255, 245, 128),
			coinReward = 2500,
			weight = 1,
			bonusDesc = "+30% Glass Sell, +20% Heat Resist, +15% Speed",
			bonuses = { sellPct = 0.30, heatResistPct = 0.20, walkSpeedPct = 0.15 },
		},
	} :: { RelicDef },
}

function RelicConfig.GetById(id: string): RelicDef?
	for _, r in ipairs(RelicConfig.RELICS) do
		if r.id == id then
			return r
		end
	end
	return nil
end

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
