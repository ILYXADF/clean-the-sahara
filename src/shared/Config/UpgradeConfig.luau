--!strict

export type UpgradeLevel = {
	value: number,
	cost: number,
	label: string?,
}

export type UpgradeDefinition = {
	title: string,
	unit: string,
	levels: { UpgradeLevel },
}

export type ToolDefinition = {
	id: string,
	name: string,
	archetype: string, -- "hand" | "shovel" | "pusher" | "vacuum"
	unlockCost: number,
	baseGrains: number,
	baseCooldown: number,
	upgradeBaseCost: number,
}

local UpgradeConfig = {
	MAX_TOOL_LEVEL = 5,
	ORDER = { "MaxCarry", "WalkSpeed", "ScoopCooldown", "GlassValue", "GlassSellBonus", "FurnaceSpeed", "FurnaceTier", "ScoopRadius", "WaterCanteen" },

	TOOLS = {
		{ id = "bare_hands", name = "Bare Hands", archetype = "hand", unlockCost = 0, baseGrains = 2, baseCooldown = 0.45, upgradeBaseCost = 10 },
		{ id = "teaspoon", name = "Teaspoon", archetype = "hand", unlockCost = 18, baseGrains = 4, baseCooldown = 0.48, upgradeBaseCost = 18 },
		{ id = "tablespoon", name = "Tablespoon", archetype = "hand", unlockCost = 55, baseGrains = 8, baseCooldown = 0.52, upgradeBaseCost = 35 },
		{ id = "sandbox_shovel", name = "Sandbox Shovel", archetype = "shovel", unlockCost = 140, baseGrains = 18, baseCooldown = 0.62, upgradeBaseCost = 75 },
		{ id = "metal_scoop", name = "Metal Scoop", archetype = "shovel", unlockCost = 320, baseGrains = 38, baseCooldown = 0.68, upgradeBaseCost = 160 },
		{ id = "garden_trowel", name = "Garden Trowel", archetype = "shovel", unlockCost = 720, baseGrains = 75, baseCooldown = 0.72, upgradeBaseCost = 350 },
		{ id = "desert_shovel", name = "Desert Shovel", archetype = "shovel", unlockCost = 1600, baseGrains = 165, baseCooldown = 0.78, upgradeBaseCost = 800 },
		{ id = "sand_pusher", name = "Wide Sand Pusher", archetype = "pusher", unlockCost = 3600, baseGrains = 340, baseCooldown = 0.72, upgradeBaseCost = 1750 },
		{ id = "mini_vac", name = "Handheld Mini-Vac", archetype = "vacuum", unlockCost = 8200, baseGrains = 220, baseCooldown = 0.28, upgradeBaseCost = 3800 },
		{ id = "dune_vacuum", name = "Industrial Dune Vacuum", archetype = "vacuum", unlockCost = 19500, baseGrains = 520, baseCooldown = 0.24, upgradeBaseCost = 9000 },
	} :: { ToolDefinition },

	STATS = {
		MaxCarry = {
			title = "Carry Capacity",
			unit = "grains",
			levels = {
				{ value = 12, cost = 0, label = "Bare Hands" },
				{ value = 35, cost = 20, label = "Small Bucket" },
				{ value = 85, cost = 75, label = "Steel Bucket" },
				{ value = 200, cost = 220, label = "Sand Sack" },
				{ value = 480, cost = 620, label = "Double Sand Sack" },
				{ value = 1150, cost = 1700, label = "Roller Cart (5 Sacks)" },
				{ value = 2700, cost = 4400, label = "Turbo Roller (5 XL Sacks)" },
				{ value = 6500, cost = 11500, label = "Mega Roller (5 Jumbo Sacks)" },
			},
		},
		WalkSpeed = {
			title = "Move Speed",
			unit = "studs/s",
			levels = {
				{ value = 16, cost = 0 },
				{ value = 18.5, cost = 20 },
				{ value = 21, cost = 65 },
				{ value = 24, cost = 180 },
				{ value = 27.5, cost = 480 },
				{ value = 31, cost = 1250 },
				{ value = 35, cost = 3200 },
			},
		},
		ScoopCooldown = {
			title = "Dig Cooldown",
			unit = "x time",
			levels = {
				{ value = 1.00, cost = 0 },
				{ value = 0.88, cost = 35 },
				{ value = 0.76, cost = 120 },
				{ value = 0.65, cost = 360 },
				{ value = 0.55, cost = 980 },
				{ value = 0.45, cost = 2600 },
				{ value = 0.36, cost = 6800 },
			},
		},
		GlassValue = {
			title = "Glass Base Value",
			unit = "coins/sand",
			levels = {
				{ value = 3, cost = 0 },
				{ value = 5, cost = 24 },
				{ value = 8, cost = 80 },
				{ value = 14, cost = 230 },
				{ value = 24, cost = 620 },
				{ value = 40, cost = 1600 },
			},
		},
		GlassSellBonus = {
			title = "Glass Sell Bonus",
			unit = "x sell coins",
			levels = {
				{ value = 1.0, cost = 0 },
				{ value = 1.25, cost = 30 },
				{ value = 1.55, cost = 110 },
				{ value = 1.95, cost = 340 },
				{ value = 2.45, cost = 950 },
				{ value = 3.1, cost = 2600 },
				{ value = 4.0, cost = 7000 },
			},
		},
		FurnaceSpeed = {
			title = "Furnace Speed",
			unit = "x speed",
			levels = {
				{ value = 1.0, cost = 0 },
				{ value = 1.25, cost = 35 },
				{ value = 1.55, cost = 120 },
				{ value = 1.9, cost = 360 },
				{ value = 2.3, cost = 950 },
			},
		},
		FurnaceTier = {
			title = "Furnace Quality",
			unit = "tier (luck)",
			levels = {
				{ value = 1, cost = 0 },
				{ value = 2, cost = 120 },
				{ value = 3, cost = 450 },
				{ value = 4, cost = 1500 },
				{ value = 5, cost = 4800 },
			},
		},
		ScoopRadius = {
			title = "Sweep Radius",
			unit = "studs",
			levels = {
				{ value = 0, cost = 0 },
				{ value = 9, cost = 75 },
				{ value = 15, cost = 260 },
				{ value = 22, cost = 750 },
			},
		},
		WaterCanteen = {
			title = "Water Canteen (+10% Heat Resist/Lv)",
			unit = "sips",
			levels = {
				{ value = 0, cost = 0 },
				{ value = 2, cost = 45 },
				{ value = 4, cost = 180 },
				{ value = 7, cost = 550 },
				{ value = 12, cost = 1500 },
			},
		},
	} :: { [string]: UpgradeDefinition },
}

local TOOLS_BY_ID: { [string]: ToolDefinition } = {}
for _, tool in UpgradeConfig.TOOLS do
	TOOLS_BY_ID[tool.id] = tool
end

function UpgradeConfig.GetToolById(toolId: string): ToolDefinition
	return TOOLS_BY_ID[toolId] or UpgradeConfig.TOOLS[1]
end

function UpgradeConfig.GetToolGrains(toolId: string, level: number): number
	local tool = UpgradeConfig.GetToolById(toolId)
	local lvl = math.clamp(level, 1, UpgradeConfig.MAX_TOOL_LEVEL)
	return math.max(tool.baseGrains + (lvl - 1), math.round(tool.baseGrains * (1 + (lvl - 1) * 0.30)))
end

function UpgradeConfig.GetToolCooldown(toolId: string, level: number): number
	local tool = UpgradeConfig.GetToolById(toolId)
	local lvl = math.clamp(level, 1, UpgradeConfig.MAX_TOOL_LEVEL)
	return tool.baseCooldown * (1 - (lvl - 1) * 0.05)
end

function UpgradeConfig.GetToolUpgradeCost(toolId: string, currentLevel: number): number?
	local tool = UpgradeConfig.GetToolById(toolId)
	if currentLevel < 1 then
		return tool.unlockCost
	end
	if currentLevel >= UpgradeConfig.MAX_TOOL_LEVEL then
		return nil
	end
	return math.round(tool.upgradeBaseCost * (1.75 ^ (currentLevel - 1)))
end

return UpgradeConfig
