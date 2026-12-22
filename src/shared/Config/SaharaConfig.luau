--!strict

local CENTER_POS = Vector3.new(0, 0, 460)

local SaharaConfig = {
	CENTER_POS = CENTER_POS,
	GRID_X = 42,
	GRID_Z = 42,
	TILE_SIZE = 8, -- 336 x 336 studs (~2x area of 240 x 240)

	MIN_DUNE_HEIGHT = 3.75,
	MAX_DUNE_HEIGHT = 27,
	GRAINS_PER_STUD = 25,

	BASECAMP_SPAWN_POS = Vector3.new(0, 5, CENTER_POS.Z + 120),
	SHOP_STAND_POS = Vector3.new(12, 0, CENTER_POS.Z + 116),
	SHOP_PROTECT_RADIUS = 11,
	PLAYER_REACH_STUDS = 10,
}

return SaharaConfig
