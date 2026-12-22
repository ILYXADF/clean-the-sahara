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
	ORDER = { "GrainsPerScoop", "ScoopRadius", "ScoopCooldown" },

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
				{ value = 0.45, cost = 0 },
				{ value = 0.35, cost = 50 },
				{ value = 0.25, cost = 160 },
				{ value = 0.18, cost = 450 },
				{ value = 0.12, cost = 1100 },
			},
		},
	} :: { [string]: UpgradeDefinition },
}

return UpgradeConfig
