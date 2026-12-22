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
	glowParts: { BasePart },
	pointLight: PointLight,
	emitter: ParticleEmitter,
	statusLabel: TextLabel,
	countLabel: TextLabel,
	lastVisualKey: string,
}

local LobbyService = {}

local pads: { PadRuntime } = {}
local remotes: Remotes.RemoteMap
local saharaServiceRef: any = nil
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

local function isPosOnPad(pos: Vector3, def: LobbyConfig.PadDefinition): boolean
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

	-- Overhead sandstone room arch
	makePart({
		name = "RoomArchTop",
		size = Vector3.new(def.size.X + 1.5, 1.4, 2.2),
		position = Vector3.new(def.position.X, topY + 6.4, def.position.Z - halfZ + 0.5),
		color = Color3.fromRGB(192, 152, 98),
		material = Enum.Material.Sandstone,
		parent = folder,
	})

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
		glowParts = glowParts,
		pointLight = pointLight,
		emitter = emitter,
		statusLabel = statusLabel,
		countLabel = countLabel,
		lastVisualKey = "idle:0",
	}
end

local function applyPadVisualState(pad: PadRuntime)
	local partyCount = #pad.party
	local remSec = if partyCount > 0 and not pad.isLaunching then math.max(0, math.ceil(pad.countdown)) else 0
	local visualKey = if pad.isLaunching
		then "launch:" .. tostring(partyCount)
		elseif partyCount > 0 then "active:" .. tostring(partyCount) .. ":" .. tostring(remSec)
		else "idle:0"

	if pad.lastVisualKey == visualKey then
		return
	end
	pad.lastVisualKey = visualKey

	local targetColor = pad.def.idleColor
	local statusText = "STEP ON PAD TO JOIN"

	if pad.isLaunching then
		targetColor = pad.def.launchColor
		statusText = "LAUNCHING..."
	elseif partyCount > 0 then
		targetColor = pad.def.activeColor
		statusText = string.format("STARTING IN %ds", remSec)
	end

	for _, part in ipairs(pad.glowParts) do
		part.Color = targetColor
	end
	pad.pointLight.Color = targetColor
	pad.emitter.Color = ColorSequence.new(targetColor)
	pad.countLabel.Text = string.format("%d / %d Players", partyCount, LobbyConfig.MAX_PARTY_SIZE)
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

	-- Remove default Baseplate and any default Studio SpawnLocation (removes the classic Roblox spawn decal/pad)
	local defaultBaseplate = Workspace:FindFirstChild("Baseplate")
	if defaultBaseplate and defaultBaseplate:IsA("BasePart") then
		defaultBaseplate:Destroy()
	end
	for _, child in ipairs(Workspace:GetChildren()) do
		if child:IsA("SpawnLocation") then
			child:Destroy()
		end
	end

	local lobbyFolder = Instance.new("Folder")
	lobbyFolder.Name = "Lobby"
	lobbyFolder.Parent = Workspace

	-- Grand Sandstone Oasis Plaza (3x larger: 260 x 260)
	makePart({
		name = "PlazaFloor",
		size = Vector3.new(260, 2, 260),
		position = Vector3.new(0, 0, -20),
		color = Color3.fromRGB(224, 189, 130),
		material = Enum.Material.Sandstone,
		parent = lobbyFolder,
	})

	-- Decorative walkways from Spawn Terrace to Fountain & Room Wings
	local walkColor = Color3.fromRGB(204, 166, 108)
	makePart({ name = "WalkNS", size = Vector3.new(16, 0.2, 175), position = Vector3.new(0, 1.05, -8), color = walkColor, material = Enum.Material.Slate, parent = lobbyFolder })
	makePart({ name = "WalkEW", size = Vector3.new(180, 0.2, 16), position = Vector3.new(0, 1.05, -12), color = walkColor, material = Enum.Material.Slate, parent = lobbyFolder })
	makePart({ name = "NorthWingWalk", size = Vector3.new(120, 0.2, 14), position = Vector3.new(0, 1.05, -56), color = walkColor, material = Enum.Material.Slate, parent = lobbyFolder })

	-- Perimeter walls & 4 corner obelisk towers
	local wallColor = Color3.fromRGB(186, 146, 94)
	makePart({ name = "WallNorth", size = Vector3.new(260, 10, 3), position = Vector3.new(0, 6, -148.5), color = wallColor, material = Enum.Material.Sandstone, parent = lobbyFolder })
	makePart({ name = "WallSouth", size = Vector3.new(260, 10, 3), position = Vector3.new(0, 6, 108.5), color = wallColor, material = Enum.Material.Sandstone, parent = lobbyFolder })
	makePart({ name = "WallWest", size = Vector3.new(3, 10, 260), position = Vector3.new(-128.5, 6, -20), color = wallColor, material = Enum.Material.Sandstone, parent = lobbyFolder })
	makePart({ name = "WallEast", size = Vector3.new(3, 10, 260), position = Vector3.new(128.5, 6, -20), color = wallColor, material = Enum.Material.Sandstone, parent = lobbyFolder })

	for idx, cPos in ipairs({
		Vector3.new(-124, 13, -144),
		Vector3.new(124, 13, -144),
		Vector3.new(-124, 13, 104),
		Vector3.new(124, 13, 104),
	}) do
		makePart({ name = "Obelisk_" .. tostring(idx), size = Vector3.new(6, 24, 6), position = cPos, color = Color3.fromRGB(178, 138, 86), material = Enum.Material.Sandstone, parent = lobbyFolder })
		makePart({ name = "ObeliskCap_" .. tostring(idx), size = Vector3.new(4, 3, 4), position = cPos + Vector3.new(0, 13.5, 0), color = Color3.fromRGB(255, 212, 84), material = Enum.Material.Neon, parent = lobbyFolder })
	end

	-- Central Oasis Fountain
	local fPos = Vector3.new(0, 1, -12)
	makePart({ name = "FountainRim", size = Vector3.new(26, 1.4, 26), position = fPos + Vector3.new(0, 0.7, 0), color = Color3.fromRGB(186, 152, 102), material = Enum.Material.Sandstone, parent = lobbyFolder })
	makePart({ name = "FountainPool", size = Vector3.new(22, 0.6, 22), position = fPos + Vector3.new(0, 1.2, 0), color = Color3.fromRGB(52, 204, 224), material = Enum.Material.Glass, canCollide = false, transparency = 0.2, parent = lobbyFolder })
	makePart({ name = "FountainSpire", size = Vector3.new(4, 10, 4), position = fPos + Vector3.new(0, 5, 0), color = Color3.fromRGB(212, 178, 118), material = Enum.Material.Sandstone, parent = lobbyFolder })
	local fTop = makePart({ name = "FountainOrb", size = Vector3.new(2.6, 2.6, 2.6), position = fPos + Vector3.new(0, 11.2, 0), color = Color3.fromRGB(115, 242, 255), material = Enum.Material.Neon, parent = lobbyFolder })
	local fEmitter = Instance.new("ParticleEmitter")
	fEmitter.Color = ColorSequence.new(Color3.fromRGB(145, 245, 255))
	fEmitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0) })
	fEmitter.Lifetime = NumberRange.new(0.8, 1.4)
	fEmitter.Rate = 22
	fEmitter.Speed = NumberRange.new(4, 8)
	fEmitter.EmissionDirection = Enum.NormalId.Top
	fEmitter.Parent = fTop

	-- 4 Decorative Palm Trees around the Fountain
	for pIdx, pOff in ipairs({ Vector3.new(-22, 1, -30), Vector3.new(22, 1, -30), Vector3.new(-22, 1, 6), Vector3.new(22, 1, 6) }) do
		makePart({ name = "LobbyPalmTrunk_" .. tostring(pIdx), size = Vector3.new(1.4, 14, 1.4), position = pOff + Vector3.new(0, 7, 0), color = Color3.fromRGB(122, 84, 50), material = Enum.Material.Wood, parent = lobbyFolder })
		makePart({ name = "LobbyPalmLeafA_" .. tostring(pIdx), size = Vector3.new(11, 0.9, 4), position = pOff + Vector3.new(0, 14.2, 0), color = Color3.fromRGB(68, 168, 76), material = Enum.Material.Grass, parent = lobbyFolder })
		makePart({ name = "LobbyPalmLeafB_" .. tostring(pIdx), size = Vector3.new(4, 0.9, 11), position = pOff + Vector3.new(0, 14.2, 0), color = Color3.fromRGB(78, 182, 84), material = Enum.Material.Grass, parent = lobbyFolder })
	end

	-- Invisible, decal-free SpawnLocation flush with PlazaFloor (removes default Roblox spawn icon/rag)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "LobbySpawn"
	spawn.Size = Vector3.new(12, 0.1, 12)
	spawn.Position = Vector3.new(LobbyConfig.LOBBY_SPAWN_POS.X, 1.05, LobbyConfig.LOBBY_SPAWN_POS.Z)
	spawn.Anchored = true
	spawn.CanCollide = false
	spawn.Transparency = 1
	spawn.Neutral = true
	spawn.Enabled = true
	spawn.Duration = 0
	for _, child in ipairs(spawn:GetChildren()) do
		if child:IsA("Decal") then
			child:Destroy()
		end
	end
	spawn.Parent = lobbyFolder

	-- Instant Deploy Portal flush on PlazaFloor right in front of Spawn for zero-friction solo entry
	local quickPos = Vector3.new(LobbyConfig.LOBBY_SPAWN_POS.X, 1.25, LobbyConfig.LOBBY_SPAWN_POS.Z - 14)
	local quickPad = makePart({
		name = "QuickDeployPad",
		size = Vector3.new(10, 0.5, 6),
		position = quickPos,
		color = Color3.fromRGB(56, 232, 145),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = lobbyFolder,
	})
	local quickPrompt = Instance.new("ProximityPrompt")
	quickPrompt.KeyboardKeyCode = Enum.KeyCode.E
	quickPrompt.ActionText = "Deploy to Sahara"
	quickPrompt.ObjectText = "Instant Solo Deploy"
	quickPrompt.HoldDuration = 0
	quickPrompt.MaxActivationDistance = 12
	quickPrompt.RequiresLineOfSight = false
	quickPrompt.Parent = quickPad
	quickPrompt.Triggered:Connect(function(player: Player)
		if not saharaServiceRef then
			return
		end
		local spawnBase = saharaServiceRef.GetSpawnPosition()
		local char = player.Character
		if char then
			char:PivotTo(CFrame.new(spawnBase))
		end
		saharaServiceRef.SetPlayerInSahara(player, true)
	end)

	local quickSign = makePart({
		name = "QuickDeploySign",
		size = Vector3.new(12, 2.4, 0.4),
		position = quickPos + Vector3.new(0, 4.8, 0),
		color = Color3.fromRGB(24, 20, 16),
		material = Enum.Material.Wood,
		canCollide = false,
		parent = lobbyFolder,
	})
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local qGui = Instance.new("SurfaceGui")
		qGui.Face = face
		qGui.Parent = quickSign
		local qLbl = Instance.new("TextLabel")
		qLbl.Size = UDim2.fromScale(1, 1)
		qLbl.BackgroundTransparency = 1
		qLbl.Font = Enum.Font.GothamBlack
		qLbl.Text = "INSTANT DEPLOY [E] — START DIGGING NOW!"
		qLbl.TextColor3 = Color3.fromRGB(115, 255, 168)
		qLbl.TextScaled = true
		qLbl.Parent = qGui
	end

	-- VIP Lounge Pedestal
	local vipPos = Vector3.new(42, 1.2, 52)
	makePart({ name = "VipPedestal", size = Vector3.new(18, 0.8, 14), position = vipPos, color = Color3.fromRGB(54, 42, 26), material = Enum.Material.Slate, parent = lobbyFolder })
	for i, cOff in ipairs({ Vector3.new(-8, 4.5, -6), Vector3.new(8, 4.5, -6), Vector3.new(-8, 4.5, 6), Vector3.new(8, 4.5, 6) }) do
		makePart({ name = "VipPillar_" .. tostring(i), size = Vector3.new(0.9, 8.2, 0.9), position = vipPos + cOff, color = Color3.fromRGB(255, 212, 84), material = Enum.Material.Neon, parent = lobbyFolder })
	end
	local vipSign = makePart({ name = "VipLoungeSign", size = Vector3.new(16, 2.8, 0.6), position = vipPos + Vector3.new(0, 7.2, -6), color = Color3.fromRGB(32, 24, 16), material = Enum.Material.Wood, parent = lobbyFolder })
	local vipGui = Instance.new("SurfaceGui")
	vipGui.Face = Enum.NormalId.Front
	vipGui.Parent = vipSign
	local vipLbl = Instance.new("TextLabel")
	vipLbl.Size = UDim2.fromScale(1, 1)
	vipLbl.BackgroundTransparency = 1
	vipLbl.Font = Enum.Font.GothamBlack
	vipLbl.Text = "VIP SAHARA CLUB — +50% CASH, +25% SPEED & 2x LUCK"
	vipLbl.TextColor3 = Color3.fromRGB(255, 224, 96)
	vipLbl.TextScaled = true
	vipLbl.Parent = vipGui

	-- Grand Welcome Archway
	local archAnchor = makePart({
		name = "ArchBanner",
		size = Vector3.new(64, 6, 2),
		position = Vector3.new(0, 16, -96),
		color = Color3.fromRGB(48, 40, 32),
		material = Enum.Material.Wood,
		parent = lobbyFolder,
	})
	makePart({ name = "ArchPillarL", size = Vector3.new(4, 18, 4), position = Vector3.new(-30, 10, -96), color = wallColor, material = Enum.Material.Sandstone, parent = lobbyFolder })
	makePart({ name = "ArchPillarR", size = Vector3.new(4, 18, 4), position = Vector3.new(30, 10, -96), color = wallColor, material = Enum.Material.Sandstone, parent = lobbyFolder })

	local archGui = Instance.new("SurfaceGui")
	archGui.Face = Enum.NormalId.Front
	archGui.Parent = archAnchor
	local archText = Instance.new("TextLabel")
	archText.Size = UDim2.fromScale(1, 1)
	archText.BackgroundTransparency = 1
	archText.Font = Enum.Font.GothamBlack
	archText.Text = "CLEAN THE SAHARA  •  8 EXPEDITION ROOMS"
	archText.TextColor3 = Color3.fromRGB(255, 224, 128)
	archText.TextScaled = true
	archText.Parent = archGui

	-- Build the 8 glowing expedition pads
	table.clear(pads)
	for _, padDef in ipairs(LobbyConfig.PADS) do
		table.insert(pads, buildPadVisuals(padDef, lobbyFolder))
	end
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
					options:SetTeleportData({ fromLobby = true })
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
				local spawnBase = if saharaServiceRef
					then saharaServiceRef.GetSpawnPosition()
					else LobbyConfig.PREVIEW_SAHARA_POS
				for index, p in ipairs(validSquad) do
					local char = p.Character
					if char then
						local angle = ((index - 1) / math.max(1, #validSquad)) * math.pi * 2
						local offset = Vector3.new(math.cos(angle) * 4, 0, math.sin(angle) * 4)
						char:PivotTo(CFrame.new(spawnBase + offset))
					end
					if saharaServiceRef then
						saharaServiceRef.SetPlayerInSahara(p, true)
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
		applyPadVisualState(pad)
		broadcastIfChanged(true)
	end)
end

local function updatePads(dt: number)
	-- Collect alive player positions once per tick instead of repeating per pad
	local alivePos: { [Player]: Vector3 } = {}
	local players = Players:GetPlayers()
	for _, p in ipairs(players) do
		local char = p.Character
		if char then
			local hum = char:FindFirstChildOfClass("Humanoid")
			local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if hum and hum.Health > 0 and hrp then
				alivePos[p] = hrp.Position
			end
		end
	end

	local anyChanged = false
	for _, pad in ipairs(pads) do
		if pad.isLaunching then
			continue
		end

		local prevCount = #pad.party
		local prevCeil = math.ceil(pad.countdown)
		local partyChanged = false

		-- Keep existing members who are still standing on the pad
		local nextParty: { Player } = {}
		local inParty: { [Player]: boolean } = {}
		for _, p in ipairs(pad.party) do
			local pos = alivePos[p]
			if pos and isPosOnPad(pos, pad.def) then
				table.insert(nextParty, p)
				inParty[p] = true
			else
				partyChanged = true
			end
		end

		-- Add new players standing on the pad up to MAX_PARTY_SIZE
		if #nextParty < LobbyConfig.MAX_PARTY_SIZE then
			for p, pos in pairs(alivePos) do
				if not inParty[p] and isPosOnPad(pos, pad.def) then
					table.insert(nextParty, p)
					inParty[p] = true
					partyChanged = true
					if #nextParty >= LobbyConfig.MAX_PARTY_SIZE then
						break
					end
				end
			end
		end

		if partyChanged or #nextParty ~= prevCount then
			pad.party = nextParty
			anyChanged = true
		end

		if #pad.party > 0 then
			pad.countdown -= dt
			if pad.countdown <= 0 then
				applyPadVisualState(pad)
				launchPad(pad)
				continue
			end
			if math.ceil(pad.countdown) ~= prevCeil then
				anyChanged = true
			end
		elseif pad.countdown ~= LobbyConfig.COUNTDOWN_SECONDS then
			pad.countdown = LobbyConfig.COUNTDOWN_SECONDS
			anyChanged = true
		end

		applyPadVisualState(pad)
	end

	if anyChanged then
		broadcastIfChanged(false)
	end
end

function LobbyService.Init(saharaService: any?)
	saharaServiceRef = saharaService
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
			local snapshot = buildSnapshot()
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
