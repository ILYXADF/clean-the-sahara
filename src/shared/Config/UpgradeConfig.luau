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
	ORDER = { "GrainsPerScoop", "MaxCarry", "FurnaceSpeed", "GlassValue", "ScoopRadius", "ScoopCooldown" },

	STATS = {
		GrainsPerScoop = {
			key = "GrainsPerScoop",
			title = "Scoop Power",
			unit = "grains/dig",
			levels = {
				{ value = 1, cost = 0 },
				{ value = 3, cost = 10 },
				{ value = 8, cost = 35 },
				{ value = 20, cost = 100 },
				{ value = 50, cost = 280 },
				{ value = 120, cost = 700 },
				{ value = 300, cost = 1800 },
			},
		},
		MaxCarry = {
			key = "MaxCarry",
			title = "Carry Capacity",
			unit = "grains",
			levels = {
				{ value = 1, cost = 0 },
				{ value = 5, cost = 6 },
				{ value = 15, cost = 25 },
				{ value = 40, cost = 80 },
				{ value = 100, cost = 240 },
				{ value = 250, cost = 650 },
			},
		},
		FurnaceSpeed = {
			key = "FurnaceSpeed",
			title = "Furnace Speed",
			unit = "s/batch",
			levels = {
				{ value = 2.0, cost = 0 },
				{ value = 1.4, cost = 15 },
				{ value = 1.0, cost = 50 },
				{ value = 0.65, cost = 160 },
				{ value = 0.35, cost = 450 },
			},
		},
		GlassValue = {
			key = "GlassValue",
			title = "Glass Quality",
			unit = "coins/glass",
			levels = {
				{ value = 3, cost = 0 },
				{ value = 5, cost = 20 },
				{ value = 8, cost = 65 },
				{ value = 14, cost = 180 },
				{ value = 24, cost = 480 },
				{ value = 40, cost = 1200 },
			},
		},
		ScoopRadius = {
			key = "ScoopRadius",
			title = "Sweep Radius",
			unit = "studs",
			levels = {
				{ value = 0, cost = 0 },
				{ value = 9, cost = 60 },
				{ value = 15, cost = 200 },
				{ value = 22, cost = 600 },
			},
		},
		ScoopCooldown = {
			key = "ScoopCooldown",
			title = "Dig Speed",
			unit = "s cooldown",
			levels = {
				{ value = 0.75, cost = 0 },
				{ value = 0.55, cost = 40 },
				{ value = 0.40, cost = 140 },
				{ value = 0.28, cost = 400 },
				{ value = 0.18, cost = 1000 },
			},
		},
	} :: { [string]: UpgradeDefinition },
}

return UpgradeConfig
