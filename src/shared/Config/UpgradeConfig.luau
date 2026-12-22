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

local UpgradeConfig = {
	ORDER = { "GrainsPerScoop", "MaxCarry", "FurnaceSpeed", "FurnaceTier", "GlassValue", "ScoopRadius", "ScoopCooldown", "WaterCanteen" },

	STATS = {
		GrainsPerScoop = {
			key = "GrainsPerScoop",
			title = "Scoop Tool",
			unit = "grains/dig",
			levels = {
				{ value = 1, cost = 0, label = "Bare Hands" },
				{ value = 3, cost = 10, label = "Sandbox Shovel" },
				{ value = 8, cost = 38, label = "Metal Scoop" },
				{ value = 18, cost = 110, label = "Garden Trowel" },
				{ value = 42, cost = 300, label = "Desert Shovel" },
				{ value = 95, cost = 780, label = "Wide Sand Pusher" },
				{ value = 220, cost = 1950, label = "Handheld Mini-Vac" },
				{ value = 520, cost = 4800, label = "Backpack Turbo Vac" },
				{ value = 1250, cost = 12000, label = "Industrial Dune Vacuum" },
			},
		},
		MaxCarry = {
			key = "MaxCarry",
			title = "Carry Container",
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
