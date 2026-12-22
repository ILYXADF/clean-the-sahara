--!strict

local CENTER_POS = Vector3.new(0, 0, 620)

local SaharaConfig = {
	CENTER_POS = CENTER_POS,
	GRID_X = 112,
	GRID_Z = 112,
	TILE_SIZE = 4, -- 448 x 448 studs at 4-stud native Terrain voxel resolution
	SECTORS_X = 4,
	SECTORS_Z = 4,
	SECTOR_NAMES = {
		"Sunbaked Flats", "Nomad Dunes", "Sunken Bazaar", "Golden Wastes",
		"Scorpion Ridge", "Pharaoh's Basin", "Mirage Hollow", "Amber Slope",
		"Caravan Crossing", "Crashed Expanse", "Sandstone Steppe", "Oasis Edge",
		"Basecamp West", "Basecamp Approach", "Basecamp Plaza", "Basecamp East",
	},

	MIN_DUNE_HEIGHT = 4.5,
	MAX_DUNE_HEIGHT = 32,
	GRAINS_PER_STUD = 35,

	BASECAMP_SPAWN_POS = Vector3.new(10, 0, CENTER_POS.Z + 156),
	SHOP_STAND_POS = Vector3.new(12, 0, CENTER_POS.Z + 168),
	SHOP_PROTECT_RADIUS = 56,
	PLAYER_REACH_STUDS = 10,

	PRESTIGE_BASE_COST = 1500,
	PRESTIGE_COST_SCALE = 2.5,
	PRESTIGE_BONUS_PER_LEVEL = 0.5,

	HEAT_GAIN_PER_SEC = 2.15,
	HEAT_COOL_PER_SEC = 24.0,
	WATER_COOL_AMOUNT = 45,
	VEHICLE_HEAT_MULT = 0.25,
}

function SaharaConfig.GetPrestigeCost(currentPrestige: number): number
	return math.round(SaharaConfig.PRESTIGE_BASE_COST * (SaharaConfig.PRESTIGE_COST_SCALE ^ currentPrestige))
end

return SaharaConfig
