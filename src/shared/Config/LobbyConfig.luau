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

	LOBBY_SPAWN_POS = Vector3.new(0, 4, 14),
	PREVIEW_SAHARA_POS = Vector3.new(0, 5, 608),

	PADS = {
		{
			id = 1,
			name = "EXPEDITION 1",
			position = Vector3.new(-22, 1.3, -22),
			size = Vector3.new(14, 0.6, 14),
			idleColor = Color3.fromRGB(255, 179, 64),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 2,
			name = "EXPEDITION 2",
			position = Vector3.new(0, 1.3, -22),
			size = Vector3.new(14, 0.6, 14),
			idleColor = Color3.fromRGB(72, 202, 255),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 3,
			name = "EXPEDITION 3",
			position = Vector3.new(22, 1.3, -22),
			size = Vector3.new(14, 0.6, 14),
			idleColor = Color3.fromRGB(255, 118, 92),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
	} :: { PadDefinition },
}

return LobbyConfig
