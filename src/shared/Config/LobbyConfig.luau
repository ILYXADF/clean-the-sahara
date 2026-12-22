--!strict

export type PadDefinition = {
	id: number,
	name: string,
	position: Vector3,
	size: Vector3,
	idleColor: Color3,
	activeColor: Color3,
	launchColor: Color3,
}

local LobbyConfig = {
	-- Set this to your published Sahara sub-place ID when ready for live TeleportService.
	-- While 0 (or in Roblox Studio), launching teleports squads to the local Sahara preview platform.
	SAHARA_PLACE_ID = 0,

	MAX_PARTY_SIZE = 5,
	MIN_PARTY_SIZE = 1,
	COUNTDOWN_SECONDS = 15,
	LAUNCH_DELAY_SECONDS = 1.2,
	DETECTION_INTERVAL = 0.2,
	POST_LAUNCH_COOLDOWN = 2.0,

	LOBBY_SPAWN_POS = Vector3.new(0, 5, 58),
	PREVIEW_SAHARA_POS = Vector3.new(10, 22, 776),

	PADS = {
		{
			id = 1,
			name = "ROOM 1: DUNES",
			position = Vector3.new(-48, 1.3, -68),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(255, 179, 64),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 2,
			name = "ROOM 2: OASIS",
			position = Vector3.new(-16, 1.3, -68),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(72, 202, 255),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 3,
			name = "ROOM 3: MIRAGE",
			position = Vector3.new(16, 1.3, -68),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(255, 118, 92),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 4,
			name = "ROOM 4: SCORCH",
			position = Vector3.new(48, 1.3, -68),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(186, 118, 255),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 5,
			name = "ROOM 5: WEST WING",
			position = Vector3.new(-74, 1.3, -24),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(68, 224, 148),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 6,
			name = "ROOM 6: CARAVAN",
			position = Vector3.new(-74, 1.3, 12),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(255, 196, 72),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 7,
			name = "ROOM 7: EAST WING",
			position = Vector3.new(74, 1.3, -24),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(96, 192, 255),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 8,
			name = "ROOM 8: PHARAOH",
			position = Vector3.new(74, 1.3, 12),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(255, 110, 168),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
	} :: { PadDefinition },
}

return LobbyConfig
