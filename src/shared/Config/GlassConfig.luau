--!strict

export type GlassTier = {
	id: string,
	name: string,
	minSand: number,
	size: Vector3,
	valueMult: number,
}

export type GlassRarity = {
	id: string,
	name: string,
	color: Color3,
	valueMult: number,
	weight: number,
}

local GlassConfig = {
	MAX_CONVEYOR_PANELS = 5,

	TIERS = {
		{
			id = "Shard",
			name = "Glass Shard",
			minSand = 1,
			size = Vector3.new(1.1, 0.18, 1.1),
			valueMult = 1.0,
		},
		{
			id = "Small",
			name = "Small Pane",
			minSand = 5,
			size = Vector3.new(1.8, 0.24, 1.5),
			valueMult = 1.25,
		},
		{
			id = "Medium",
			name = "Medium Panel",
			minSand = 20,
			size = Vector3.new(2.5, 0.30, 2.0),
			valueMult = 1.6,
		},
		{
			id = "Large",
			name = "Large Slab",
			minSand = 60,
			size = Vector3.new(3.2, 0.38, 2.5),
			valueMult = 2.1,
		},
		{
			id = "Giant",
			name = "Giant Crystal Sheet",
			minSand = 150,
			size = Vector3.new(3.9, 0.48, 3.0),
			valueMult = 3.0,
		},
	} :: { GlassTier },

	RARITIES = {
		{ id = "Common", name = "Clear", color = Color3.fromRGB(168, 240, 255), valueMult = 1.0, weight = 70 },
		{ id = "Uncommon", name = "Emerald", color = Color3.fromRGB(92, 235, 148), valueMult = 1.6, weight = 18 },
		{ id = "Rare", name = "Cobalt", color = Color3.fromRGB(78, 152, 255), valueMult = 2.8, weight = 7.5 },
		{ id = "Epic", name = "Amethyst", color = Color3.fromRGB(186, 108, 255), valueMult = 5.0, weight = 3.0 },
		{ id = "Legendary", name = "Solar Gold", color = Color3.fromRGB(255, 214, 68), valueMult = 10.0, weight = 1.1 },
		{ id = "Mythic", name = "Starlight", color = Color3.fromRGB(255, 118, 238), valueMult = 25.0, weight = 0.4 },
	} :: { GlassRarity },
}

local TIERS_BY_ID: { [string]: GlassTier } = {}
for _, tier in GlassConfig.TIERS do
	TIERS_BY_ID[tier.id] = tier
end

local RARITIES_BY_ID: { [string]: GlassRarity } = {}
for _, rarity in GlassConfig.RARITIES do
	RARITIES_BY_ID[rarity.id] = rarity
end

-- Per-tier luck scaling aligned 1:1 with GlassConfig.RARITIES
local RARITY_TIER_SCALE = { 0, 0.25, 0.55, 0.9, 1.4, 2.0 }

function GlassConfig.GetBaseMeltTime(sandAmount: number): number
	return 3.5 + 2.2 * math.log(math.max(1, sandAmount))
end

function GlassConfig.GetTierById(id: string): GlassTier
	return TIERS_BY_ID[id] or GlassConfig.TIERS[1]
end

function GlassConfig.GetTierForSand(sandAmount: number): GlassTier
	local chosen = GlassConfig.TIERS[1]
	for _, tier in GlassConfig.TIERS do
		if sandAmount >= tier.minSand then
			chosen = tier
		end
	end
	return chosen
end

function GlassConfig.GetRarityById(id: string): GlassRarity
	return RARITIES_BY_ID[id] or GlassConfig.RARITIES[1]
end

function GlassConfig.RollRarity(furnaceTier: number): GlassRarity
	local t = math.max(1, furnaceTier) - 1
	local rarities = GlassConfig.RARITIES
	local total = 0
	for i, r in rarities do
		total += r.weight * (1 + t * (RARITY_TIER_SCALE[i] or 0))
	end
	local roll = math.random() * total
	local acc = 0
	for i, r in rarities do
		acc += r.weight * (1 + t * (RARITY_TIER_SCALE[i] or 0))
		if roll <= acc then
			return r
		end
	end
	return rarities[1]
end

return GlassConfig
