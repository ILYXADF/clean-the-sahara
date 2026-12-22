--!strict

local CENTER_POS = Vector3.new(0, 0, 460)

local SaharaConfig = {
	CENTER_POS = CENTER_POS,
	GRID_X = 42,
	GRID_Z = 42,
	TILE_SIZE = 8, -- 336 x 336 studs (~2x area of 240 x 240)

	MIN_DUNE_HEIGHT = 2.5,
	MAX_DUNE_HEIGHT = 18,
	GRAINS_PER_STUD = 25,

	BASECAMP_POS = Vector3.new(0, 0.5, CENTER_POS.Z + 148),
	BASECAMP_SPAWN_POS = Vector3.new(0, 5, CENTER_POS.Z + 148),
	BASECAMP_CLEAR_RADIUS = 20,

	SHOP_STAND_POS = Vector3.new(10, 1, CENTER_POS.Z + 144),
	PLAYER_REACH_STUDS = 10,
}

return SaharaConfig
