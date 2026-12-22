--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LobbyConfig = require(Shared:WaitForChild("Config"):WaitForChild("LobbyConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

type PadRuntime = {
	def: LobbyConfig.PadDefinition,
	party: { Player },
	countdown: number,
	isLaunching: boolean,
	lastTick: number,
	glowParts: { BasePart },
	topMat: BasePart,
	pointLight: PointLight,
	emitter: ParticleEmitter,
	statusLabel: TextLabel,
	countLabel: TextLabel,
}

local LobbyService = {}

local pads: { PadRuntime } = {}
local remotes: {
	StartExpedition: RemoteEvent,
	PadStateChanged: RemoteEvent,
	LaunchTransition: RemoteEvent,
}
local lastBroadcastSignature = ""

local function makePart(props: {
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material?,
	anchored: boolean?,
	canCollide: boolean?,
	transparency: number?,
	parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.name
	part.Size = props.size
	part.Position = props.position
	part.Color = props.color
	part.Material = props.material or Enum.Material.SmoothPlastic
	part.Anchored = if props.anchored ~= nil then props.anchored else true
	part.CanCollide = if props.canCollide ~= nil then props.canCollide else true
	part.Transparency = props.transparency or 0
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = props.parent
	return part
end

local function isPlayerAliveOnPad(player: Player, def: LobbyConfig.PadDefinition): boolean
	local character = player.Character
	if not character then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not humanoid or humanoid.Health <= 0 or not hrp then
		return false
	end

	local pos = hrp.Position
	local halfX = def.size.X * 0.5
	local halfZ = def.size.Z * 0.5
	local dx = math.abs(pos.X - def.position.X)
	local dz = math.abs(pos.Z - def.position.Z)
	local padTopY = def.position.Y + def.size.Y * 0.5

	return dx <= halfX and dz <= halfZ and pos.Y >= padTopY - 1.5 and pos.Y <= padTopY + 12
end

local function buildPadVisuals(def: LobbyConfig.PadDefinition, parent: Instance): PadRuntime
	local folder = Instance.new("Folder")
	folder.Name = "ExpeditionPad_" .. tostring(def.id)
	folder.Parent = parent

	-- Dark stone base
	makePart({
		name = "Base",
		size = def.size,
		position = def.position,
		color = Color3.fromRGB(48, 44, 40),
		material = Enum.Material.Slate,
		parent = folder,
	})

	local glowParts: { BasePart } = {}
	local topY = def.position.Y + def.size.Y * 0.5
	local halfX = def.size.X * 0.5
	local halfZ = def.size.Z * 0.5

	-- Semi-transparent glowing top mat
	local topMat = makePart({
		name = "GlowMat",
		size = Vector3.new(def.size.X - 1.2, 0.1, def.size.Z - 1.2),
		position = Vector3.new(def.position.X, topY + 0.06, def.position.Z),
		color = def.idleColor,
		material = Enum.Material.Neon,
		canCollide = false,
		transparency = 0.55,
		parent = folder,
	})
	table.insert(glowParts, topMat)

	-- 4 neon perimeter border strips
	local stripThickness = 0.6
	local stripHeight = 0.25
	local borderSpecs = {
		{ Vector3.new(def.size.X, stripHeight, stripThickness), Vector3.new(0, topY + stripHeight * 0.5, -halfZ + stripThickness * 0.5) },
		{ Vector3.new(def.size.X, stripHeight, stripThickness), Vector3.new(0, topY + stripHeight * 0.5, halfZ - stripThickness * 0.5) },
		{ Vector3.new(stripThickness, stripHeight, def.size.Z - stripThickness * 2), Vector3.new(-halfX + stripThickness * 0.5, topY + stripHeight * 0.5, 0) },
		{ Vector3.new(stripThickness, stripHeight, def.size.Z - stripThickness * 2), Vector3.new(halfX - stripThickness * 0.5, topY + stripHeight * 0.5, 0) },
	}
	for i, spec in ipairs(borderSpecs) do
		local strip = makePart({
			name = "BorderStrip_" .. tostring(i),
			size = spec[1],
			position = Vector3.new(def.position.X, 0, def.position.Z) + spec[2],
			color = def.idleColor,
			material = Enum.Material.Neon,
			canCollide = false,
			parent = folder,
		})
		table.insert(glowParts, strip)
	end

	-- 4 corner light pillars
	local pillarHeight = 5.5
	local cornerOffsets = {
		Vector3.new(-halfX + 0.5, topY + pillarHeight * 0.5, -halfZ + 0.5),
		Vector3.new(halfX - 0.5, topY + pillarHeight * 0.5, -halfZ + 0.5),
		Vector3.new(-halfX + 0.5, topY + pillarHeight * 0.5, halfZ - 0.5),
		Vector3.new(halfX - 0.5, topY + pillarHeight * 0.5, halfZ - 0.5),
	}
	for i, offset in ipairs(cornerOffsets) do
		local pillar = makePart({
			name = "CornerPillar_" .. tostring(i),
			size = Vector3.new(0.55, pillarHeight, 0.55),
			position = Vector3.new(def.position.X, 0, def.position.Z) + offset,
			color = def.idleColor,
			material = Enum.Material.Neon,
			canCollide = false,
			transparency = 0.2,
			parent = folder,
		})
		table.insert(glowParts, pillar)
	end

	-- Ground light + rising light motes
	local pointLight = Instance.new("PointLight")
	pointLight.Color = def.idleColor
	pointLight.Brightness = 2.2
	pointLight.Range = 24
	pointLight.Parent = topMat

	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(def.idleColor)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(1.2, 2.0)
	emitter.Rate = 18
	emitter.Speed = NumberRange.new(2, 4)
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.Parent = topMat

	-- Overhead BillboardGui
	local anchor = makePart({
		name = "SignAnchor",
		size = Vector3.new(1, 1, 1),
		position = Vector3.new(def.position.X, topY + 7.5, def.position.Z),
		color = Color3.new(1, 1, 1),
		canCollide = false,
		transparency = 1,
		parent = folder,
	})

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(220, 96)
	billboard.MaxDistance = 70
	billboard.AlwaysOnTop = false
	billboard.Parent = anchor

	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.fromRGB(24, 20, 16)
	frame.BackgroundTransparency = 0.2
	frame.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = frame

	local stroke = Instance.new("UIStroke")
	stroke.Color = def.idleColor
	stroke.Thickness = 2
	stroke.Parent = frame

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.new(1, -12, 0, 28)
	titleLabel.Position = UDim2.fromOffset(6, 6)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.Text = def.name
	titleLabel.TextColor3 = Color3.fromRGB(255, 232, 175)
	titleLabel.TextScaled = true
	titleLabel.Parent = frame

	local countLabel = Instance.new("TextLabel")
	countLabel.Size = UDim2.new(1, -12, 0, 28)
	countLabel.Position = UDim2.fromOffset(6, 34)
	countLabel.BackgroundTransparency = 1
	countLabel.Font = Enum.Font.GothamBold
	countLabel.Text = "0 / " .. tostring(LobbyConfig.MAX_PARTY_SIZE) .. " Players"
	countLabel.TextColor3 = Color3.new(1, 1, 1)
	countLabel.TextScaled = true
	countLabel.Parent = frame

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, -12, 0, 24)
	statusLabel.Position = UDim2.fromOffset(6, 64)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.GothamMedium
	statusLabel.Text = "STEP ON PAD TO JOIN"
	statusLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
	statusLabel.TextScaled = true
	statusLabel.Parent = frame

	return {
		def = def,
		party = {},
		countdown = LobbyConfig.COUNTDOWN_SECONDS,
		isLaunching = false,
		lastTick = os.clock(),
		glowParts = glowParts,
		topMat = topMat,
		pointLight = pointLight,
		emitter = emitter,
		statusLabel = statusLabel,
		countLabel = countLabel,
	}
end

local function applyPadVisualState(pad: PadRuntime)
	local targetColor = pad.def.idleColor
	local statusText = "STEP ON PAD TO JOIN"

	if pad.isLaunching then
		targetColor = pad.def.launchColor
		statusText = "LAUNCHING..."
	elseif #pad.party > 0 then
		targetColor = pad.def.activeColor
		statusText = string.format("STARTING IN %ds", math.max(0, math.ceil(pad.countdown)))
	end

	for _, part in ipairs(pad.glowParts) do
		part.Color = targetColor
	end
	pad.pointLight.Color = targetColor
	pad.emitter.Color = ColorSequence.new(targetColor)
	pad.countLabel.Text = string.format("%d / %d Players", #pad.party, LobbyConfig.MAX_PARTY_SIZE)
	pad.statusLabel.Text = statusText
end

local function buildWorld()
	local existingLobby = Workspace:FindFirstChild("Lobby")
	if existingLobby then
		existingLobby:Destroy()
	end
	local existingPlaceholder = Workspace:FindFirstChild("SaharaPlaceholder")
	if existingPlaceholder then
		existingPlaceholder:Destroy()
	end

	-- Remove default Baseplate if present so our sandstone plaza is clean
	local defaultBaseplate = Workspace:FindFirstChild("Baseplate")
	if defaultBaseplate and defaultBaseplate:IsA("BasePart") then
		defaultBaseplate:Destroy()
	end

	local lobbyFolder = Instance.new("Folder")
	lobbyFolder.Name = "Lobby"
	lobbyFolder.Parent = Workspace

	-- Warm sandstone plaza
	makePart({
		name = "PlazaFloor",
		size = Vector3.new(96, 2, 96),
		position = Vector3.new(0, 0, -4),
		color = Color3.fromRGB(224, 189, 130),
		material = Enum.Material.Sandstone,
		parent = lobbyFolder,
	})

	-- Low perimeter walls
	local wallColor = Color3.fromRGB(186, 146, 94)
	makePart({ name = "WallNorth", size = Vector3.new(96, 5, 2), position = Vector3.new(0, 3.5, -51), color = wallColor, material = Enum.Material.Sandstone, parent = lobbyFolder })
	makePart({ name = "WallSouth", size = Vector3.new(96, 5, 2), position = Vector3.new(0, 3.5, 43), color = wallColor, material = Enum.Material.Sandstone, parent = lobbyFolder })
	makePart({ name = "WallWest", size = Vector3.new(2, 5, 96), position = Vector3.new(-47, 3.5, -4), color = wallColor, material = Enum.Material.Sandstone, parent = lobbyFolder })
	makePart({ name = "WallEast", size = Vector3.new(2, 5, 96), position = Vector3.new(47, 3.5, -4), color = wallColor, material = Enum.Material.Sandstone, parent = lobbyFolder })

	-- SpawnLocation facing the pads
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.Position = LobbyConfig.LOBBY_SPAWN_POS - Vector3.new(0, 2.5, 0)
	spawn.Anchored = true
	spawn.Color = Color3.fromRGB(168, 128, 82)
	spawn.Material = Enum.Material.WoodPlanks
	spawn.Duration = 0
	spawn.Parent = lobbyFolder

	-- Welcome arch behind the pads
	local archAnchor = makePart({
		name = "ArchBanner",
		size = Vector3.new(34, 4, 1),
		position = Vector3.new(0, 12, -36),
		color = Color3.fromRGB(48, 40, 32),
		material = Enum.Material.Wood,
		parent = lobbyFolder,
	})
	makePart({ name = "ArchPillarL", size = Vector3.new(2, 12, 2), position = Vector3.new(-16, 7, -36), color = wallColor, material = Enum.Material.Sandstone, parent = lobbyFolder })
	makePart({ name = "ArchPillarR", size = Vector3.new(2, 12, 2), position = Vector3.new(16, 7, -36), color = wallColor, material = Enum.Material.Sandstone, parent = lobbyFolder })

	local archGui = Instance.new("SurfaceGui")
	archGui.Face = Enum.NormalId.Front
	archGui.Parent = archAnchor
	local archText = Instance.new("TextLabel")
	archText.Size = UDim2.fromScale(1, 1)
	archText.BackgroundTransparency = 1
	archText.Font = Enum.Font.GothamBlack
	archText.Text = "CLEAN THE SAHARA  •  STEP ON A GLOWING PAD TO DEPLOY"
	archText.TextColor3 = Color3.fromRGB(255, 224, 128)
	archText.TextScaled = true
	archText.Parent = archGui

	-- Build the 3 glowing expedition pads
	table.clear(pads)
	for _, padDef in ipairs(LobbyConfig.PADS) do
		table.insert(pads, buildPadVisuals(padDef, lobbyFolder))
	end

	-- Build Sahara Placeholder platform for Studio / SAHARA_PLACE_ID == 0 testing
	local placeholderFolder = Instance.new("Folder")
	placeholderFolder.Name = "SaharaPlaceholder"
	placeholderFolder.Parent = Workspace

	local pPos = LobbyConfig.PREVIEW_SAHARA_POS
	makePart({
		name = "SaharaSandPlatform",
		size = Vector3.new(100, 2, 100),
		position = pPos - Vector3.new(0, 4, 0),
		color = Color3.fromRGB(238, 206, 120),
		material = Enum.Material.Sand,
		parent = placeholderFolder,
	})

	local signPart = makePart({
		name = "ComingNextSign",
		size = Vector3.new(26, 5, 1),
		position = pPos + Vector3.new(0, 6, -24),
		color = Color3.fromRGB(48, 40, 32),
		material = Enum.Material.Wood,
		parent = placeholderFolder,
	})
	local signGui = Instance.new("SurfaceGui")
	signGui.Face = Enum.NormalId.Front
	signGui.Parent = signPart
	local signLabel = Instance.new("TextLabel")
	signLabel.Size = UDim2.fromScale(1, 1)
	signLabel.BackgroundTransparency = 1
	signLabel.Font = Enum.Font.GothamBlack
	signLabel.Text = "SAHARA MAP (COMING NEXT)"
	signLabel.TextColor3 = Color3.fromRGB(255, 232, 145)
	signLabel.TextScaled = true
	signLabel.Parent = signGui

	-- Return to Lobby pad
	local returnPad = makePart({
		name = "ReturnToLobbyPad",
		size = Vector3.new(10, 0.6, 10),
		position = pPos + Vector3.new(0, -2.7, 18),
		color = Color3.fromRGB(70, 220, 140),
		material = Enum.Material.Neon,
		parent = placeholderFolder,
	})
	local returnBillboard = Instance.new("BillboardGui")
	returnBillboard.Size = UDim2.fromOffset(180, 50)
	returnBillboard.StudsOffset = Vector3.new(0, 4, 0)
	returnBillboard.MaxDistance = 60
	returnBillboard.Parent = returnPad
	local returnLabel = Instance.new("TextLabel")
	returnLabel.Size = UDim2.fromScale(1, 1)
	returnLabel.BackgroundColor3 = Color3.fromRGB(20, 28, 22)
	returnLabel.BackgroundTransparency = 0.2
	returnLabel.Font = Enum.Font.GothamBold
	returnLabel.Text = "RETURN TO LOBBY"
	returnLabel.TextColor3 = Color3.new(1, 1, 1)
	returnLabel.TextScaled = true
	returnLabel.Parent = returnBillboard

	local returnCooldown: { [Player]: number } = {}
	returnPad.Touched:Connect(function(hit: BasePart)
		local character = hit.Parent
		if not character then
			return
		end
		local player = Players:GetPlayerFromCharacter(character)
		if not player then
			return
		end
		local now = os.clock()
		if returnCooldown[player] and now - returnCooldown[player] < 1.5 then
			return
		end
		returnCooldown[player] = now
		local model = character :: Model
		model:PivotTo(CFrame.new(LobbyConfig.LOBBY_SPAWN_POS))
	end)
end

local function buildSnapshot(): ({ any }, string)
	local snapshot = {}
	local sigParts = {}
	for _, pad in ipairs(pads) do
		local userIds = {}
		for _, p in ipairs(pad.party) do
			table.insert(userIds, p.UserId)
		end
		local remaining = if #pad.party > 0 and not pad.isLaunching
			then math.max(0, math.ceil(pad.countdown))
			else LobbyConfig.COUNTDOWN_SECONDS
		table.insert(snapshot, {
			id = pad.def.id,
			name = pad.def.name,
			userIds = userIds,
			countdown = remaining,
			isLaunching = pad.isLaunching,
		})
		table.insert(sigParts, string.format(
			"%d:%s:%d:%s",
			pad.def.id,
			table.concat(userIds, ","),
			remaining,
			tostring(pad.isLaunching)
		))
	end
	return snapshot, table.concat(sigParts, "|")
end

local function broadcastIfChanged(force: boolean?)
	local snapshot, sig = buildSnapshot()
	if force or sig ~= lastBroadcastSignature then
		lastBroadcastSignature = sig
		remotes.PadStateChanged:FireAllClients(snapshot)
	end
end

local function launchPad(pad: PadRuntime)
	if pad.isLaunching or #pad.party < LobbyConfig.MIN_PARTY_SIZE then
		return
	end

	pad.isLaunching = true
	local squad = table.clone(pad.party)
	applyPadVisualState(pad)
	broadcastIfChanged(true)

	local isLiveTeleport = (not RunService:IsStudio()) and (LobbyConfig.SAHARA_PLACE_ID > 0)
	for _, player in ipairs(squad) do
		remotes.LaunchTransition:FireClient(player, {
			phase = "start",
			count = #squad,
			isStudioPreview = not isLiveTeleport,
		})
	end

	task.spawn(function()
		task.wait(LobbyConfig.LAUNCH_DELAY_SECONDS)

		-- Filter to players still connected
		local validSquad = {}
		for _, p in ipairs(squad) do
			if p.Parent == Players then
				table.insert(validSquad, p)
			end
		end

		if #validSquad > 0 then
			if isLiveTeleport then
				local ok, err = pcall(function()
					local code = TeleportService:ReserveServer(LobbyConfig.SAHARA_PLACE_ID)
					local options = Instance.new("TeleportOptions")
					options.ReservedServerAccessCode = code
					TeleportService:TeleportAsync(LobbyConfig.SAHARA_PLACE_ID, validSquad, options)
				end)
				if not ok then
					warn("[LobbyService] Teleport failed:", err)
					for _, p in ipairs(validSquad) do
						remotes.LaunchTransition:FireClient(p, {
							phase = "error",
							message = "Teleport failed. Please try again.",
						})
					end
				end
			else
				-- Studio / placeholder drop zone
				for index, p in ipairs(validSquad) do
					local char = p.Character
					if char then
						local angle = ((index - 1) / math.max(1, #validSquad)) * math.pi * 2
						local offset = Vector3.new(math.cos(angle) * 4, 0, math.sin(angle) * 4)
						char:PivotTo(CFrame.new(LobbyConfig.PREVIEW_SAHARA_POS + offset))
					end
					remotes.LaunchTransition:FireClient(p, {
						phase = "arrived",
					})
				end
			end
		end

		task.wait(LobbyConfig.POST_LAUNCH_COOLDOWN)
		table.clear(pad.party)
		pad.countdown = LobbyConfig.COUNTDOWN_SECONDS
		pad.isLaunching = false
		pad.lastTick = os.clock()
		applyPadVisualState(pad)
		broadcastIfChanged(true)
	end)
end

local function updatePads(dt: number)
	for _, pad in ipairs(pads) do
		if pad.isLaunching then
			continue
		end

		-- Keep existing members who are still standing on the pad
		local nextParty: { Player } = {}
		local inParty: { [Player]: boolean } = {}
		for _, p in ipairs(pad.party) do
			if p.Parent == Players and isPlayerAliveOnPad(p, pad.def) then
				table.insert(nextParty, p)
				inParty[p] = true
			end
		end

		-- Add new players standing on the pad up to MAX_PARTY_SIZE
		if #nextParty < LobbyConfig.MAX_PARTY_SIZE then
			for _, p in ipairs(Players:GetPlayers()) do
				if not inParty[p] and isPlayerAliveOnPad(p, pad.def) then
					table.insert(nextParty, p)
					inParty[p] = true
					if #nextParty >= LobbyConfig.MAX_PARTY_SIZE then
						break
					end
				end
			end
		end

		pad.party = nextParty

		if #pad.party > 0 then
			pad.countdown -= dt
			if pad.countdown <= 0 then
				applyPadVisualState(pad)
				launchPad(pad)
				continue
			end
		else
			pad.countdown = LobbyConfig.COUNTDOWN_SECONDS
		end

		applyPadVisualState(pad)
	end

	broadcastIfChanged(false)
end

function LobbyService.Init()
	remotes = Remotes.Get()
	buildWorld()

	remotes.StartExpedition.OnServerEvent:Connect(function(player: Player, padId: any)
		if typeof(padId) ~= "number" then
			return
		end
		for _, pad in ipairs(pads) do
			if pad.def.id == padId and not pad.isLaunching then
				for _, member in ipairs(pad.party) do
					if member == player then
						launchPad(pad)
						return
					end
				end
			end
		end
	end)

	Players.PlayerAdded:Connect(function(player: Player)
		task.defer(function()
			local snapshot, _ = buildSnapshot()
			remotes.PadStateChanged:FireClient(player, snapshot)
		end)
	end)

	task.spawn(function()
		local lastTime = os.clock()
		while true do
			task.wait(LobbyConfig.DETECTION_INTERVAL)
			local now = os.clock()
			local dt = now - lastTime
			lastTime = now
			updatePads(dt)
		end
	end)
end

return LobbyService
