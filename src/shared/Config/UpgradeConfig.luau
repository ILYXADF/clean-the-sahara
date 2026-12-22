--!strict

export type UpgradeLevel = {
	value: number,
	cost: number,
}

export type UpgradeDefinition = {
	key: string,
	title: string,
	unit: string,
	levels: { UpgradeLevel },
}

local UpgradeConfig = {
	ORDER = { "GrainsPerScoop", "MaxCarry", "FurnaceSpeed", "FurnaceTier", "GlassValue", "ScoopRadius", "ScoopCooldown", "WaterCanteen" },

	STATS = {
		GrainsPerScoop = {
			key = "GrainsPerScoop",
			title = "Scoop Power",
			unit = "grains/dig",
			levels = {
				{ value = 1, cost = 0 },
				{ value = 3, cost = 10 },
				{ value = 8, cost = 38 },
				{ value = 20, cost = 115 },
				{ value = 50, cost = 320 },
				{ value = 120, cost = 850 },
				{ value = 300, cost = 2200 },
			},
		},
		MaxCarry = {
			key = "MaxCarry",
			title = "Carry Capacity",
			unit = "grains",
			levels = {
				{ value = 1, cost = 0 },
				{ value = 5, cost = 6 },
				{ value = 15, cost = 28 },
				{ value = 40, cost = 95 },
				{ value = 100, cost = 280 },
				{ value = 250, cost = 780 },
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
		GlassValue = {
			key = "GlassValue",
			title = "Glass Quality",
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
		ScoopCooldown = {
			key = "ScoopCooldown",
			title = "Dig Speed",
			unit = "s cooldown",
			levels = {
				{ value = 0.75, cost = 0 },
				{ value = 0.55, cost = 45 },
				{ value = 0.40, cost = 160 },
				{ value = 0.28, cost = 460 },
				{ value = 0.18, cost = 1200 },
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

return UpgradeConfig
