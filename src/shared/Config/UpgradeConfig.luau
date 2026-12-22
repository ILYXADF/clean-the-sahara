--!strict

export type UpgradeLevel = {
	value: number,
	cost: number,
	label: string?,
}

export type UpgradeDefinition = {
	key: string,
	title: string,
	unit: string,
	levels: { UpgradeLevel },
}

export type ToolDefinition = {
	id: string,
	name: string,
	unlockCost: number,
	baseGrains: number,
	baseCooldown: number,
	upgradeBaseCost: number,
}

local UpgradeConfig = {
	MAX_TOOL_LEVEL = 5,
	ORDER = { "MaxCarry", "WalkSpeed", "ScoopCooldown", "GlassValue", "GlassSellBonus", "FurnaceSpeed", "FurnaceTier", "ScoopRadius", "WaterCanteen" },

	TOOLS = {
		{ id = "bare_hands", name = "Bare Hands", unlockCost = 0, baseGrains = 1, baseCooldown = 0.55, upgradeBaseCost = 8 },
		{ id = "teaspoon", name = "Teaspoon", unlockCost = 10, baseGrains = 2, baseCooldown = 0.65, upgradeBaseCost = 14 },
		{ id = "tablespoon", name = "Tablespoon", unlockCost = 30, baseGrains = 5, baseCooldown = 0.80, upgradeBaseCost = 25 },
		{ id = "sandbox_shovel", name = "Sandbox Shovel", unlockCost = 85, baseGrains = 12, baseCooldown = 1.00, upgradeBaseCost = 55 },
		{ id = "metal_scoop", name = "Metal Scoop", unlockCost = 220, baseGrains = 28, baseCooldown = 1.20, upgradeBaseCost = 130 },
		{ id = "garden_trowel", name = "Garden Trowel", unlockCost = 550, baseGrains = 60, baseCooldown = 1.40, upgradeBaseCost = 300 },
		{ id = "desert_shovel", name = "Desert Shovel", unlockCost = 1350, baseGrains = 135, baseCooldown = 1.65, upgradeBaseCost = 700 },
		{ id = "sand_pusher", name = "Wide Sand Pusher", unlockCost = 3200, baseGrains = 300, baseCooldown = 1.95, upgradeBaseCost = 1600 },
		{ id = "mini_vac", name = "Handheld Mini-Vac", unlockCost = 7500, baseGrains = 680, baseCooldown = 2.30, upgradeBaseCost = 3600 },
		{ id = "dune_vacuum", name = "Industrial Dune Vacuum", unlockCost = 18000, baseGrains = 1600, baseCooldown = 2.70, upgradeBaseCost = 8500 },
	} :: { ToolDefinition },

	STATS = {
		MaxCarry = {
			key = "MaxCarry",
			title = "Carry Capacity",
			unit = "grains",
			levels = {
				{ value = 1, cost = 0, label = "Bare Hands" },
				{ value = 8, cost = 8, label = "Small Bucket" },
				{ value = 25, cost = 35, label = "Steel Bucket" },
				{ value = 65, cost = 120, label = "Sand Sack" },
				{ value = 160, cost = 360, label = "Double Sand Sack" },
				{ value = 400, cost = 1050, label = "Roller Cart (5 Sacks)" },
				{ value = 1000, cost = 2900, label = "Turbo Roller (5 XL Sacks)" },
				{ value = 2500, cost = 7800, label = "Mega Roller (5 Jumbo Sacks)" },
			},
		},
		WalkSpeed = {
			key = "WalkSpeed",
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
			key = "ScoopCooldown",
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
			key = "GlassValue",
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
			key = "GlassSellBonus",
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
			key = "FurnaceSpeed",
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
			key = "FurnaceTier",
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
			key = "ScoopRadius",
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
			key = "WaterCanteen",
			title = "Water Canteen",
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

function UpgradeConfig.GetToolById(toolId: string): ToolDefinition
	for _, tool in ipairs(UpgradeConfig.TOOLS) do
		if tool.id == toolId then
			return tool
		end
	end
	return UpgradeConfig.TOOLS[1]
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
