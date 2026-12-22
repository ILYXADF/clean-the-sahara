--!strict

export type GlassTier = {
	id: string,
	name: string,
	minSand: number,
	size: Vector3,
	color: Color3,
	meltTime: number,
	valueMult: number,
}

local GlassConfig = {
	MAX_CONVEYOR_PANELS = 5,

	TIERS = {
		{
			id = "Shard",
			name = "Glass Shard",
			minSand = 1,
			size = Vector3.new(1.1, 0.18, 1.1),
			color = Color3.fromRGB(168, 240, 255),
			meltTime = 8,
			valueMult = 1.0,
		},
		{
			id = "Small",
			name = "Small Pane",
			minSand = 5,
			size = Vector3.new(1.8, 0.24, 1.5),
			color = Color3.fromRGB(110, 224, 255),
			meltTime = 14,
			valueMult = 1.25,
		},
		{
			id = "Medium",
			name = "Medium Panel",
			minSand = 20,
			size = Vector3.new(2.5, 0.30, 2.0),
			color = Color3.fromRGB(64, 200, 255),
			meltTime = 24,
			valueMult = 1.6,
		},
		{
			id = "Large",
			name = "Large Slab",
			minSand = 60,
			size = Vector3.new(3.2, 0.38, 2.5),
			color = Color3.fromRGB(70, 145, 255),
			meltTime = 38,
			valueMult = 2.1,
		},
		{
			id = "Giant",
			name = "Giant Crystal Sheet",
			minSand = 150,
			size = Vector3.new(3.9, 0.48, 3.0),
			color = Color3.fromRGB(165, 255, 228),
			meltTime = 55,
			valueMult = 3.0,
		},
	} :: { GlassTier },
}

function GlassConfig.GetTierById(id: string): GlassTier
	for _, tier in ipairs(GlassConfig.TIERS) do
		if tier.id == id then
			return tier
		end
	end
	return GlassConfig.TIERS[1]
end

function GlassConfig.GetTierForSand(sandAmount: number): GlassTier
	local chosen = GlassConfig.TIERS[1]
	for _, tier in ipairs(GlassConfig.TIERS) do
		if sandAmount >= tier.minSand then
			chosen = tier
		end
	end
	return chosen
end

return GlassConfig
