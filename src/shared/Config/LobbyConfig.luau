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
	COUNTDOWN_SECONDS = 8,
	LAUNCH_DELAY_SECONDS = 1.0,
	DETECTION_INTERVAL = 0.2,
	POST_LAUNCH_COOLDOWN = 2.0,

	LOBBY_SPAWN_POS = Vector3.new(0, 4.5, 18),
	PREVIEW_SAHARA_POS = Vector3.new(10, 22, 776),

	PADS = {
		{
			id = 1,
			name = "EXPEDITION PAD 1",
			position = Vector3.new(-48, 1.3, -68),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(255, 179, 64),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 2,
			name = "EXPEDITION PAD 2",
			position = Vector3.new(-16, 1.3, -68),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(72, 202, 255),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 3,
			name = "EXPEDITION PAD 3",
			position = Vector3.new(16, 1.3, -68),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(255, 118, 92),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 4,
			name = "EXPEDITION PAD 4",
			position = Vector3.new(48, 1.3, -68),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(186, 118, 255),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 5,
			name = "EXPEDITION PAD 5",
			position = Vector3.new(-74, 1.3, -24),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(68, 224, 148),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 6,
			name = "EXPEDITION PAD 6",
			position = Vector3.new(-74, 1.3, 12),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(255, 196, 72),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 7,
			name = "EXPEDITION PAD 7",
			position = Vector3.new(74, 1.3, -24),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(96, 192, 255),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
		{
			id = 8,
			name = "EXPEDITION PAD 8",
			position = Vector3.new(74, 1.3, 12),
			size = Vector3.new(16, 0.6, 16),
			idleColor = Color3.fromRGB(255, 110, 168),
			activeColor = Color3.fromRGB(56, 232, 145),
			launchColor = Color3.fromRGB(255, 235, 95),
		},
	} :: { PadDefinition },
}

return LobbyConfig
