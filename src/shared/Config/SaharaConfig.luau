--!strict

local CENTER_POS = Vector3.new(0, 0, 460)

local SaharaConfig = {
	CENTER_POS = CENTER_POS,
	GRID_X = 84,
	GRID_Z = 84,
	TILE_SIZE = 4, -- 336 x 336 studs at 4-stud native Terrain voxel resolution

	MIN_DUNE_HEIGHT = 3.75,
	MAX_DUNE_HEIGHT = 27,
	GRAINS_PER_STUD = 30,

	BASECAMP_SPAWN_POS = Vector3.new(10, 5, CENTER_POS.Z + 104),
	SHOP_STAND_POS = Vector3.new(12, 0, CENTER_POS.Z + 116),
	SHOP_PROTECT_RADIUS = 42,
	PLAYER_REACH_STUDS = 10,

	PRESTIGE_BASE_COST = 1500,
	PRESTIGE_COST_SCALE = 2.5,
	PRESTIGE_BONUS_PER_LEVEL = 0.5,

	HEAT_GAIN_PER_SEC = 6.5,
	HEAT_COOL_PER_SEC = 24.0,
	WATER_COOL_AMOUNT = 45,
}

function SaharaConfig.GetPrestigeCost(currentPrestige: number): number
	return math.round(SaharaConfig.PRESTIGE_BASE_COST * (SaharaConfig.PRESTIGE_COST_SCALE ^ currentPrestige))
end

return SaharaConfig
