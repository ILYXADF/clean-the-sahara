--!strict

local CENTER_POS = Vector3.new(0, 0, 400)

local SaharaConfig = {
	CENTER_POS = CENTER_POS,
	GRID_X = 30,
	GRID_Z = 30,
	TILE_SIZE = 8, -- 240 x 240 studs (~5.76x larger than 100 x 100)

	MIN_DUNE_HEIGHT = 2.5,
	MAX_DUNE_HEIGHT = 18,
	GRAINS_PER_STUD = 25,

	BASECAMP_POS = Vector3.new(0, 0.5, CENTER_POS.Z + 108),
	BASECAMP_SPAWN_POS = Vector3.new(0, 5, CENTER_POS.Z + 108),
	BASECAMP_CLEAR_RADIUS = 20,

	SHOP_STAND_POS = Vector3.new(10, 1, CENTER_POS.Z + 104),
	PLAYER_REACH_STUDS = 10,
}

return SaharaConfig
