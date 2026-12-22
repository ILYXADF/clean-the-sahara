--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LobbyConfig = require(Shared:WaitForChild("Config"):WaitForChild("LobbyConfig"))
local SaharaConfig = require(Shared:WaitForChild("Config"):WaitForChild("SaharaConfig"))
local UpgradeConfig = require(Shared:WaitForChild("Config"):WaitForChild("UpgradeConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

type TileData = {
	id: number,
	gx: number,
	gz: number,
	part: Part,
	cap: Part?,
	hp: number,
	maxHp: number,
	origHeight: number,
	height: number,
	pos: Vector3,
	protected: boolean,
}

type PlayerState = {
	coins: number,
	carriedGrains: number,
	carriedGlass: number,
	furnaceSand: number,
	furnaceGlass: number,
	furnaceProgress: number,
	totalGrains: number,
	inSahara: boolean,
	lastScoop: number,
	upgrades: { [string]: number },
}

local SaharaService = {}

local remotes: Remotes.RemoteMap
local tilesById: { [number]: TileData } = {}
local gridTiles: { [number]: { [number]: TileData? } } = {}
local dunesFolderRef: Folder? = nil
local playerStates: { [Player]: PlayerState } = {}
local totalWorldGrains = 0
local clearedWorldGrains = 0
local computedSpawnPos = SaharaConfig.BASECAMP_SPAWN_POS
local computedShopPos = SaharaConfig.SHOP_STAND_POS
local gridOriginX = 0
local gridOriginZ = 0
local nextTileId = 1

local MAX_SLOPE_DIFF = 2.4
local physicsQueue: { { gx: number, gz: number } } = {}
local physicsQueued: { [string]: boolean } = {}
local lastSlideVfxTime = 0

local function enqueuePhysicsCell(gx: number, gz: number)
	if gx < 0 or gx >= SaharaConfig.GRID_X or gz < 0 or gz >= SaharaConfig.GRID_Z then
		return
	end
	local key = tostring(gx) .. ":" .. tostring(gz)
	if physicsQueued[key] then
		return
	end
	physicsQueued[key] = true
	table.insert(physicsQueue, { gx = gx, gz = gz })
end

local function enqueuePhysicsAround(gx: number, gz: number)
	enqueuePhysicsCell(gx, gz)
	enqueuePhysicsCell(gx - 1, gz)
	enqueuePhysicsCell(gx + 1, gz)
	enqueuePhysicsCell(gx, gz - 1)
	enqueuePhysicsCell(gx, gz + 1)
end

local function makePart(props: {
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	material: Enum.Material?,
	canCollide: boolean?,
	parent: Instance,
}): Part
	local part = Instance.new("Part")
	part.Name = props.name
	part.Size = props.size
	part.Position = props.position
	part.Color = props.color
	part.Material = props.material or Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = if props.canCollide ~= nil then props.canCollide else true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = props.parent
	return part
end

local function getUpgradeValue(state: PlayerState, key: string): number
	local def = UpgradeConfig.STATS[key]
	local level = state.upgrades[key] or 1
	local entry = def.levels[level] or def.levels[1]
	return entry.value
end

local function pushPlayerStats(player: Player)
	local state = playerStates[player]
	if not state then
		return
	end
	remotes.PlayerStatsUpdated:FireClient(player, {
		coins = state.coins,
		carriedGrains = state.carriedGrains,
		carriedGlass = state.carriedGlass,
		furnaceSand = state.furnaceSand,
		furnaceGlass = state.furnaceGlass,
		totalGrains = state.totalGrains,
		inSahara = state.inSahara,
		upgrades = state.upgrades,
	})
end

local function pushSaharaProgress(targetPlayer: Player?)
	local percent = if totalWorldGrains > 0 then (clearedWorldGrains / totalWorldGrains) * 100 else 0
	local payload = {
		clearedGrains = clearedWorldGrains,
		totalGrains = totalWorldGrains,
		percent = percent,
	}
	if targetPlayer then
		remotes.SaharaProgressUpdated:FireClient(targetPlayer, payload)
	else
		remotes.SaharaProgressUpdated:FireAllClients(payload)
	end
end

local function computeRawDuneHeight(gx: number, gz: number): number
	local nx = gx * 0.085
	local nz = gz * 0.085
	local n1 = math.noise(nx, nz, 1.7) -- roughly -0.5 .. 0.5
	local n2 = math.noise(nx * 2.0, nz * 2.0, 4.3) * 0.3
	local ridge = math.sin(gx * 0.16 + gz * 0.11) * 0.22
	local normalized = math.clamp((n1 + n2 + ridge + 0.55) / 1.1, 0, 1)
	return SaharaConfig.MIN_DUNE_HEIGHT
		+ normalized * (SaharaConfig.MAX_DUNE_HEIGHT - SaharaConfig.MIN_DUNE_HEIGHT)
end

local function getCellHeight(gx: number, gz: number): number
	local col = gridTiles[gx]
	if not col then
		return 0
	end
	local tile = col[gz]
	if not tile or tile.hp <= 0 then
		return 0
	end
	return tile.height
end

local function updateSmoothCap(gx: number, gz: number)
	local col = gridTiles[gx]
	local tile = if col then col[gz] else nil
	if not tile or tile.hp <= 0 then
		return
	end
	local cap = tile.cap
	if not cap then
		return
	end

	local hL = if gx > 0 then getCellHeight(gx - 1, gz) else tile.height
	local hR = if gx < SaharaConfig.GRID_X - 1 then getCellHeight(gx + 1, gz) else tile.height
	local hU = if gz > 0 then getCellHeight(gx, gz - 1) else tile.height
	local hD = if gz < SaharaConfig.GRID_Z - 1 then getCellHeight(gx, gz + 1) else tile.height

	local normal = Vector3.new(
		-(hR - hL) / (2 * SaharaConfig.TILE_SIZE),
		1,
		-(hD - hU) / (2 * SaharaConfig.TILE_SIZE)
	).Unit

	local right = Vector3.new(1, 0, 0)
	local back = right:Cross(normal).Unit
	local orthoRight = normal:Cross(back).Unit
	local topPos = Vector3.new(tile.pos.X, tile.height - 0.55, tile.pos.Z)
	cap.CFrame = CFrame.fromMatrix(topPos, orthoRight, normal, back)
	cap.Color = tile.part.Color
end

local function refreshCapsAround(gx: number, gz: number)
	updateSmoothCap(gx, gz)
	updateSmoothCap(gx - 1, gz)
	updateSmoothCap(gx + 1, gz)
	updateSmoothCap(gx, gz - 1)
	updateSmoothCap(gx, gz + 1)
end

local function buildShopStand(basecampFolder: Folder, standPos: Vector3)
	local standFolder = Instance.new("Folder")
	standFolder.Name = "ShopStand"
	standFolder.Parent = basecampFolder

	-- Wooden counter
	local counter = makePart({
		name = "Counter",
		size = Vector3.new(8, 3.2, 4),
		position = standPos + Vector3.new(0, 1.6, 0),
		color = Color3.fromRGB(132, 86, 48),
		material = Enum.Material.WoodPlanks,
		parent = standFolder,
	})

	-- Countertop trim
	makePart({
		name = "CounterTop",
		size = Vector3.new(8.6, 0.4, 4.6),
		position = standPos + Vector3.new(0, 3.4, 0),
		color = Color3.fromRGB(178, 128, 76),
		material = Enum.Material.Wood,
		parent = standFolder,
	})

	-- 4 support posts
	local postOffsets = {
		Vector3.new(-3.6, 5.2, -1.6),
		Vector3.new(3.6, 5.2, -1.6),
		Vector3.new(-3.6, 5.2, 1.6),
		Vector3.new(3.6, 5.2, 1.6),
	}
	for i, offset in ipairs(postOffsets) do
		makePart({
			name = "Post_" .. tostring(i),
			size = Vector3.new(0.5, 7, 0.5),
			position = standPos + offset,
			color = Color3.fromRGB(110, 72, 40),
			material = Enum.Material.Wood,
			parent = standFolder,
		})
	end

	-- Striped canopy roof
	local stripeColors = {
		Color3.fromRGB(230, 88, 62),
		Color3.fromRGB(250, 240, 215),
		Color3.fromRGB(230, 88, 62),
		Color3.fromRGB(250, 240, 215),
	}
	for i, col in ipairs(stripeColors) do
		local xOff = -3.15 + (i - 1) * 2.1
		makePart({
			name = "Canopy_" .. tostring(i),
			size = Vector3.new(2.1, 0.45, 5.4),
			position = standPos + Vector3.new(xOff, 8.9, 0),
			color = col,
			material = Enum.Material.Fabric,
			parent = standFolder,
		})
	end

	-- Sign facing south/north on the canopy front
	local signPart = makePart({
		name = "ShopSign",
		size = Vector3.new(7.6, 1.6, 0.3),
		position = standPos + Vector3.new(0, 7.6, -1.8),
		color = Color3.fromRGB(44, 34, 24),
		material = Enum.Material.Wood,
		parent = standFolder,
	})
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.Parent = signPart
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.Text = "UPGRADE SHOP — PRESS [E]"
		label.TextColor3 = Color3.fromRGB(255, 224, 128)
		label.TextScaled = true
		label.Parent = gui
	end

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 218, 130)
	light.Brightness = 2
	light.Range = 20
	light.Parent = counter

	-- Upgrade Shop Counter prompt (right side of counter)
	local upgradePad = makePart({
		name = "UpgradeCounterPad",
		size = Vector3.new(2.2, 0.3, 1.4),
		position = standPos + Vector3.new(2.4, 3.7, 0),
		color = Color3.fromRGB(245, 198, 72),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = standFolder,
	})

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenShopPrompt"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.ActionText = "Open Upgrades"
	prompt.ObjectText = "Upgrade Shop"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = upgradePad

	prompt.Triggered:Connect(function(player: Player)
		local state = playerStates[player]
		if state and state.inSahara then
			remotes.OpenShop:FireClient(player)
		end
	end)

	-- Glass Sell Counter (left side of counter)
	local sellTray = makePart({
		name = "SellTray",
		size = Vector3.new(2.4, 0.3, 1.6),
		position = standPos + Vector3.new(-2.4, 3.7, 0),
		color = Color3.fromRGB(92, 232, 255),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = standFolder,
	})
	local sellPrompt = Instance.new("ProximityPrompt")
	sellPrompt.Name = "SellGlassPrompt"
	sellPrompt.KeyboardKeyCode = Enum.KeyCode.E
	sellPrompt.ActionText = "Sell Glass"
	sellPrompt.ObjectText = "Sell Counter"
	sellPrompt.HoldDuration = 0
	sellPrompt.MaxActivationDistance = 10
	sellPrompt.RequiresLineOfSight = false
	sellPrompt.Parent = sellTray

	sellPrompt.Triggered:Connect(function(player: Player)
		local state = playerStates[player]
		if state and state.inSahara and state.carriedGlass > 0 then
			local glassPrice = getUpgradeValue(state, "GlassValue")
			state.coins += state.carriedGlass * glassPrice
			state.carriedGlass = 0
			pushPlayerStats(player)
		end
	end)

	-- Sahara Furnace beside the Shop Stand
	local furnacePos = standPos + Vector3.new(-9, 0, 0)
	local furnaceFolder = Instance.new("Folder")
	furnaceFolder.Name = "SaharaFurnace"
	furnaceFolder.Parent = standFolder

	local kilnBase = makePart({
		name = "KilnBase",
		size = Vector3.new(5.5, 4.5, 5.5),
		position = furnacePos + Vector3.new(0, 2.25, 0),
		color = Color3.fromRGB(72, 62, 56),
		material = Enum.Material.Slate,
		parent = furnaceFolder,
	})
	makePart({
		name = "KilnChimney",
		size = Vector3.new(2.2, 4.0, 2.2),
		position = furnacePos + Vector3.new(0, 6.5, 0),
		color = Color3.fromRGB(58, 50, 46),
		material = Enum.Material.Slate,
		parent = furnaceFolder,
	})
	local fireChamber = makePart({
		name = "FireChamber",
		size = Vector3.new(2.6, 2.0, 0.5),
		position = furnacePos + Vector3.new(0, 1.5, -2.6),
		color = Color3.fromRGB(255, 118, 36),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = furnaceFolder,
	})
	local furnaceLight = Instance.new("PointLight")
	furnaceLight.Color = Color3.fromRGB(255, 138, 48)
	furnaceLight.Brightness = 2.5
	furnaceLight.Range = 22
	furnaceLight.Parent = fireChamber

	local embers = Instance.new("ParticleEmitter")
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 160, 45))
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0),
	})
	embers.Lifetime = NumberRange.new(0.8, 1.4)
	embers.Rate = 12
	embers.Speed = NumberRange.new(2, 5)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.Parent = fireChamber

	local furnaceBillboard = Instance.new("BillboardGui")
	furnaceBillboard.Size = UDim2.fromOffset(230, 54)
	furnaceBillboard.StudsOffset = Vector3.new(0, 7.5, 0)
	furnaceBillboard.MaxDistance = 65
	furnaceBillboard.Parent = kilnBase
	local furnaceLabel = Instance.new("TextLabel")
	furnaceLabel.Size = UDim2.fromScale(1, 1)
	furnaceLabel.BackgroundColor3 = Color3.fromRGB(24, 20, 16)
	furnaceLabel.BackgroundTransparency = 0.2
	furnaceLabel.Font = Enum.Font.GothamBlack
	furnaceLabel.Text = "SAHARA FURNACE — [E] SMELT / COLLECT GLASS"
	furnaceLabel.TextColor3 = Color3.fromRGB(255, 186, 92)
	furnaceLabel.TextScaled = true
	furnaceLabel.Parent = furnaceBillboard

	local furnacePrompt = Instance.new("ProximityPrompt")
	furnacePrompt.Name = "FurnacePrompt"
	furnacePrompt.KeyboardKeyCode = Enum.KeyCode.E
	furnacePrompt.ActionText = "Load Sand / Take Glass"
	furnacePrompt.ObjectText = "Sahara Furnace"
	furnacePrompt.HoldDuration = 0
	furnacePrompt.MaxActivationDistance = 12
	furnacePrompt.RequiresLineOfSight = false
	furnacePrompt.Parent = kilnBase

	furnacePrompt.Triggered:Connect(function(player: Player)
		local state = playerStates[player]
		if not state or not state.inSahara then
			return
		end
		local changed = false
		if state.furnaceGlass > 0 then
			state.carriedGlass += state.furnaceGlass
			state.furnaceGlass = 0
			changed = true
		end
		if state.carriedGrains > 0 then
			state.furnaceSand += state.carriedGrains
			state.carriedGrains = 0
			changed = true
		end
		if changed then
			pushPlayerStats(player)
		end
	end)
end

local function createSandTile(gx: number, gz: number, wx: number, wz: number, height: number, isProtected: boolean, hpOverride: number?): TileData
	local dunesFolder = dunesFolderRef :: Folder
	local hp = hpOverride or math.max(1, math.round(height * SaharaConfig.GRAINS_PER_STUD))
	local heightRatio = math.clamp(
		(height - SaharaConfig.MIN_DUNE_HEIGHT)
			/ (SaharaConfig.MAX_DUNE_HEIGHT - SaharaConfig.MIN_DUNE_HEIGHT),
		0,
		1
	)
	local sandColor = if isProtected
		then Color3.fromRGB(214, 178, 114)
		else Color3.fromRGB(
			math.round(224 + heightRatio * 24),
			math.round(186 + heightRatio * 26),
			math.round(104 + heightRatio * 22)
		)

	local pos = Vector3.new(wx, height * 0.5, wz)
	local id = nextTileId
	nextTileId += 1

	local part = makePart({
		name = "SandTile_" .. tostring(id),
		size = Vector3.new(SaharaConfig.TILE_SIZE, height, SaharaConfig.TILE_SIZE),
		position = pos,
		color = sandColor,
		material = Enum.Material.Sand,
		parent = dunesFolder,
	})
	part:SetAttribute("TileId", id)
	part:SetAttribute("HP", hp)
	part:SetAttribute("MaxHP", hp)
	part:SetAttribute("OrigHeight", height)
	part:SetAttribute("Protected", isProtected)

	local cap = makePart({
		name = "Cap",
		size = Vector3.new(SaharaConfig.TILE_SIZE * 1.18, 1.4, SaharaConfig.TILE_SIZE * 1.18),
		position = Vector3.new(wx, height - 0.55, wz),
		color = sandColor,
		material = Enum.Material.Sand,
		parent = part,
	})
	cap.CanQuery = false

	local tileData: TileData = {
		id = id,
		gx = gx,
		gz = gz,
		part = part,
		cap = cap,
		hp = hp,
		maxHp = hp,
		origHeight = height,
		height = height,
		pos = pos,
		protected = isProtected,
	}
	tilesById[id] = tileData
	gridTiles[gx][gz] = tileData
	return tileData
end

local function buildSaharaWorld()
	local existingMap = Workspace:FindFirstChild("SaharaMap")
	if existingMap then
		existingMap:Destroy()
	end
	local existingPlaceholder = Workspace:FindFirstChild("SaharaPlaceholder")
	if existingPlaceholder then
		existingPlaceholder:Destroy()
	end

	local mapFolder = Instance.new("Folder")
	mapFolder.Name = "SaharaMap"
	mapFolder.Parent = Workspace

	local center = SaharaConfig.CENTER_POS
	local spanX = SaharaConfig.GRID_X * SaharaConfig.TILE_SIZE
	local spanZ = SaharaConfig.GRID_Z * SaharaConfig.TILE_SIZE

	-- Desert bedrock floor (top surface at Y = 0)
	makePart({
		name = "DesertBedrock",
		size = Vector3.new(spanX + 20, 4, spanZ + 20),
		position = center - Vector3.new(0, 2, 0),
		color = Color3.fromRGB(110, 96, 80),
		material = Enum.Material.Slate,
		parent = mapFolder,
	})

	-- Low sandstone boundary walls around the 240x240 desert
	local wallColor = Color3.fromRGB(186, 146, 94)
	local halfX = spanX * 0.5 + 10
	local halfZ = spanZ * 0.5 + 10
	makePart({ name = "WallN", size = Vector3.new(spanX + 22, 8, 2), position = center + Vector3.new(0, 4, -halfZ), color = wallColor, material = Enum.Material.Sandstone, parent = mapFolder })
	makePart({ name = "WallS", size = Vector3.new(spanX + 22, 8, 2), position = center + Vector3.new(0, 4, halfZ), color = wallColor, material = Enum.Material.Sandstone, parent = mapFolder })
	makePart({ name = "WallW", size = Vector3.new(2, 8, spanZ + 22), position = center + Vector3.new(-halfX, 4, 0), color = wallColor, material = Enum.Material.Sandstone, parent = mapFolder })
	makePart({ name = "WallE", size = Vector3.new(2, 8, spanZ + 22), position = center + Vector3.new(halfX, 4, 0), color = wallColor, material = Enum.Material.Sandstone, parent = mapFolder })

	-- Rolling Dunes Grid (fills entire Sahara; shop rests on a leveled sand plateau)
	local basecampFolder = Instance.new("Folder")
	basecampFolder.Name = "Basecamp"
	basecampFolder.Parent = mapFolder

	local dunesFolder = Instance.new("Folder")
	dunesFolder.Name = "Dunes"
	dunesFolder.Parent = mapFolder
	dunesFolderRef = dunesFolder

	table.clear(tilesById)
	table.clear(gridTiles)
	table.clear(physicsQueue)
	table.clear(physicsQueued)
	totalWorldGrains = 0
	clearedWorldGrains = 0
	nextTileId = 1

	local startX = center.X - spanX * 0.5 + SaharaConfig.TILE_SIZE * 0.5
	local startZ = center.Z - spanZ * 0.5 + SaharaConfig.TILE_SIZE * 0.5
	gridOriginX = startX
	gridOriginZ = startZ

	local shopGridX = math.clamp(math.round((SaharaConfig.SHOP_STAND_POS.X - startX) / SaharaConfig.TILE_SIZE), 0, SaharaConfig.GRID_X - 1)
	local shopGridZ = math.clamp(math.round((SaharaConfig.SHOP_STAND_POS.Z - startZ) / SaharaConfig.TILE_SIZE), 0, SaharaConfig.GRID_Z - 1)
	local shopBaseY = computeRawDuneHeight(shopGridX, shopGridZ)
	computedShopPos = Vector3.new(SaharaConfig.SHOP_STAND_POS.X, shopBaseY, SaharaConfig.SHOP_STAND_POS.Z)

	local spawnGridX = math.clamp(math.round((SaharaConfig.BASECAMP_SPAWN_POS.X - startX) / SaharaConfig.TILE_SIZE), 0, SaharaConfig.GRID_X - 1)
	local spawnGridZ = math.clamp(math.round((SaharaConfig.BASECAMP_SPAWN_POS.Z - startZ) / SaharaConfig.TILE_SIZE), 0, SaharaConfig.GRID_Z - 1)
	local spawnSurfaceY = computeRawDuneHeight(spawnGridX, spawnGridZ)
	computedSpawnPos = Vector3.new(SaharaConfig.BASECAMP_SPAWN_POS.X, spawnSurfaceY + 4, SaharaConfig.BASECAMP_SPAWN_POS.Z)

	for gx = 0, SaharaConfig.GRID_X - 1 do
		gridTiles[gx] = {}
		for gz = 0, SaharaConfig.GRID_Z - 1 do
			local wx = startX + gx * SaharaConfig.TILE_SIZE
			local wz = startZ + gz * SaharaConfig.TILE_SIZE

			local sdx = wx - computedShopPos.X
			local sdz = wz - computedShopPos.Z
			local shopDist = math.sqrt(sdx * sdx + sdz * sdz)
			local isProtected = shopDist <= SaharaConfig.SHOP_PROTECT_RADIUS

			local height = if isProtected then shopBaseY else computeRawDuneHeight(gx, gz)
			local tileData = createSandTile(gx, gz, wx, wz, height, isProtected)
			if not isProtected then
				totalWorldGrains += tileData.hp
			end
		end
	end

	for gx = 0, SaharaConfig.GRID_X - 1 do
		for gz = 0, SaharaConfig.GRID_Z - 1 do
			updateSmoothCap(gx, gz)
		end
	end

	buildShopStand(basecampFolder, computedShopPos)
end

local function applyDamageToTile(tile: TileData, damage: number): number
	if tile.protected or tile.hp <= 0 then
		return 0
	end
	local taken = math.min(tile.hp, damage)
	tile.hp -= taken
	clearedWorldGrains += taken

	if tile.hp <= 0 then
		tilesById[tile.id] = nil
		if gridTiles[tile.gx] then
			gridTiles[tile.gx][tile.gz] = nil
		end
		tile.height = 0
		tile.part:Destroy()
	else
		local ratio = tile.hp / tile.maxHp
		local newHeight = math.max(0.35, tile.origHeight * ratio)
		tile.height = newHeight
		tile.part.Size = Vector3.new(SaharaConfig.TILE_SIZE, newHeight, SaharaConfig.TILE_SIZE)
		tile.part.Position = Vector3.new(tile.pos.X, newHeight * 0.5, tile.pos.Z)
		tile.part:SetAttribute("HP", tile.hp)
	end
	refreshCapsAround(tile.gx, tile.gz)
	enqueuePhysicsAround(tile.gx, tile.gz)

	return taken
end

function SaharaService.GetSpawnPosition(): Vector3
	return computedSpawnPos
end

function SaharaService.SetPlayerInSahara(player: Player, isInSahara: boolean)
	local state = playerStates[player]
	if not state then
		return
	end
	state.inSahara = isInSahara
	pushPlayerStats(player)
	pushSaharaProgress(player)
end

function SaharaService.Init()
	remotes = Remotes.Get()

	-- Warm Sahara desert lighting
	Lighting.ClockTime = 14.5
	Lighting.Ambient = Color3.fromRGB(145, 128, 102)
	Lighting.OutdoorAmbient = Color3.fromRGB(168, 146, 114)
	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmo = Instance.new("Atmosphere")
		atmo.Density = 0.28
		atmo.Color = Color3.fromRGB(238, 214, 174)
		atmo.Decay = Color3.fromRGB(214, 176, 124)
		atmo.Glare = 0.3
		atmo.Haze = 1.4
		atmo.Parent = Lighting
	end

	buildSaharaWorld()

	local function initPlayer(player: Player)
		if not playerStates[player] then
			playerStates[player] = {
				coins = 0,
				carriedGrains = 0,
				carriedGlass = 0,
				furnaceSand = 0,
				furnaceGlass = 0,
				furnaceProgress = 0,
				totalGrains = 0,
				inSahara = false,
				lastScoop = 0,
				upgrades = {
					GrainsPerScoop = 1,
					MaxCarry = 1,
					FurnaceSpeed = 1,
					GlassValue = 1,
					ScoopRadius = 1,
					ScoopCooldown = 1,
				},
			}
		end
		task.defer(function()
			pushPlayerStats(player)
			pushSaharaProgress(player)
		end)
	end

	for _, p in ipairs(Players:GetPlayers()) do
		initPlayer(p)
	end
	Players.PlayerAdded:Connect(initPlayer)
	Players.PlayerRemoving:Connect(function(player: Player)
		playerStates[player] = nil
	end)

	remotes.ScoopSand.OnServerEvent:Connect(function(player: Player, tileId: any)
		if typeof(tileId) ~= "number" then
			return
		end
		local state = playerStates[player]
		if not state or not state.inSahara then
			return
		end

		local cooldown = getUpgradeValue(state, "ScoopCooldown")
		local now = os.clock()
		if now - state.lastScoop < (cooldown - 0.03) then
			return
		end

		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local hrp = if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not humanoid or humanoid.Health <= 0 or not hrp then
			return
		end

		local target = tilesById[tileId]
		if not target or target.protected or target.hp <= 0 then
			return
		end

		local radius = getUpgradeValue(state, "ScoopRadius")
		local dx = target.pos.X - hrp.Position.X
		local dz = target.pos.Z - hrp.Position.Z
		local distXZ = math.sqrt(dx * dx + dz * dz)
		if distXZ > (SaharaConfig.PLAYER_REACH_STUDS + radius) then
			return
		end

		if distXZ > SaharaConfig.TILE_SIZE * 0.9 then
			local look = hrp.CFrame.LookVector
			local lookXZ = Vector3.new(look.X, 0, look.Z)
			local toTileXZ = Vector3.new(dx, 0, dz)
			if lookXZ.Magnitude > 0.01 and toTileXZ.Magnitude > 0.01 then
				if lookXZ.Unit:Dot(toTileXZ.Unit) < 0.15 then
					return
				end
			end
		end

		local maxCarry = getUpgradeValue(state, "MaxCarry")
		local remainingSpace = maxCarry - state.carriedGrains
		if remainingSpace <= 0 then
			return
		end

		state.lastScoop = now
		local power = getUpgradeValue(state, "GrainsPerScoop")
		local totalTaken = applyDamageToTile(target, math.min(power, remainingSpace))

		if radius > 0 and totalTaken < remainingSpace then
			local targetX = target.pos.X
			local targetZ = target.pos.Z
			local rSq = radius * radius
			local neighbors: { TileData } = {}
			for _, other in pairs(tilesById) do
				if other.id ~= target.id and other.hp > 0 then
					local ox = other.pos.X - targetX
					local oz = other.pos.Z - targetZ
					if (ox * ox + oz * oz) <= rSq then
						table.insert(neighbors, other)
					end
				end
			end
			for _, other in ipairs(neighbors) do
				local left = remainingSpace - totalTaken
				if left <= 0 then
					break
				end
				totalTaken += applyDamageToTile(other, math.min(power, left))
			end
		end

		if totalTaken > 0 then
			state.carriedGrains += totalTaken
			state.totalGrains += totalTaken
			pushPlayerStats(player)
			pushSaharaProgress(nil)
		end
	end)

	remotes.BuyUpgrade.OnServerEvent:Connect(function(player: Player, key: any)
		if typeof(key) ~= "string" then
			return
		end
		local state = playerStates[player]
		local def = UpgradeConfig.STATS[key]
		if not state or not state.inSahara or not def then
			return
		end

		local currentLevel = state.upgrades[key] or 1
		local nextEntry = def.levels[currentLevel + 1]
		if not nextEntry or state.coins < nextEntry.cost then
			return
		end

		state.coins -= nextEntry.cost
		state.upgrades[key] = currentLevel + 1
		pushPlayerStats(player)
	end)

	remotes.ReturnToLobby.OnServerEvent:Connect(function(player: Player)
		local state = playerStates[player]
		if not state or not state.inSahara then
			return
		end
		state.inSahara = false
		local char = player.Character
		if char then
			char:PivotTo(CFrame.new(LobbyConfig.LOBBY_SPAWN_POS))
		end
		pushPlayerStats(player)
	end)

	-- Furnace smelting loop: converts loaded sand into glass batches
	task.spawn(function()
		while true do
			task.wait(0.2)
			for player, state in pairs(playerStates) do
				if state.inSahara and state.furnaceSand > 0 then
					state.furnaceProgress += 0.2
					local smeltTime = getUpgradeValue(state, "FurnaceSpeed")
					if state.furnaceProgress >= smeltTime then
						state.furnaceProgress = 0
						local batchSize = math.max(5, math.ceil(getUpgradeValue(state, "MaxCarry") * 0.5))
						local smelted = math.min(state.furnaceSand, batchSize)
						state.furnaceSand -= smelted
						state.furnaceGlass += smelted
						pushPlayerStats(player)
					end
				end
			end
		end
	end)

	-- Angle-of-repose sand falling physics loop
	task.spawn(function()
		local dirs = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }
		while true do
			task.wait(0.12)
			local processed = 0
			while #physicsQueue > 0 and processed < 24 do
				local cell = table.remove(physicsQueue, 1) :: { gx: number, gz: number }
				physicsQueued[tostring(cell.gx) .. ":" .. tostring(cell.gz)] = nil
				processed += 1

				local lowTile = if gridTiles[cell.gx] then gridTiles[cell.gx][cell.gz] else nil
				if lowTile and lowTile.protected then
					continue
				end
				local lowHeight = if lowTile and lowTile.hp > 0 then lowTile.height else 0

				-- Find tallest non-protected neighbor exceeding angle of repose
				local bestNeighbor: TileData? = nil
				local bestDiff = MAX_SLOPE_DIFF
				for _, d in ipairs(dirs) do
					local nx = cell.gx + d[1]
					local nz = cell.gz + d[2]
					local nCol = gridTiles[nx]
					local neighbor = if nCol then nCol[nz] else nil
					if neighbor and not neighbor.protected and neighbor.hp > 0 then
						local diff = neighbor.height - lowHeight
						if diff > bestDiff then
							bestDiff = diff
							bestNeighbor = neighbor
						end
					end
				end

				if bestNeighbor then
					local transferHeight = (bestDiff - MAX_SLOPE_DIFF * 0.5) * 0.45
					local transferGrains = math.clamp(
						math.round(transferHeight * SaharaConfig.GRAINS_PER_STUD),
						1,
						bestNeighbor.hp
					)
					if transferGrains > 0 then
						local fromTop = Vector3.new(bestNeighbor.pos.X, bestNeighbor.height, bestNeighbor.pos.Z)
						-- Remove grains from taller neighbor without crediting player
						bestNeighbor.hp -= transferGrains
						if bestNeighbor.hp <= 0 then
							tilesById[bestNeighbor.id] = nil
							if gridTiles[bestNeighbor.gx] then
								gridTiles[bestNeighbor.gx][bestNeighbor.gz] = nil
							end
							bestNeighbor.height = 0
							bestNeighbor.part:Destroy()
						else
							local nH = math.max(0.35, bestNeighbor.hp / SaharaConfig.GRAINS_PER_STUD)
							bestNeighbor.height = nH
							bestNeighbor.origHeight = nH
							bestNeighbor.part.Size = Vector3.new(SaharaConfig.TILE_SIZE, nH, SaharaConfig.TILE_SIZE)
							bestNeighbor.part.Position = Vector3.new(bestNeighbor.pos.X, nH * 0.5, bestNeighbor.pos.Z)
							bestNeighbor.part:SetAttribute("HP", bestNeighbor.hp)
							bestNeighbor.part:SetAttribute("MaxHP", math.max(bestNeighbor.maxHp, bestNeighbor.hp))
							bestNeighbor.part:SetAttribute("OrigHeight", nH)
						end

						-- Add grains into lower cell (re-spawn if previously dug to 0)
						local wx = gridOriginX + cell.gx * SaharaConfig.TILE_SIZE
						local wz = gridOriginZ + cell.gz * SaharaConfig.TILE_SIZE
						if lowTile and lowTile.hp > 0 then
							lowTile.hp += transferGrains
							local lH = math.max(0.35, lowTile.hp / SaharaConfig.GRAINS_PER_STUD)
							lowTile.height = lH
							lowTile.origHeight = lH
							lowTile.maxHp = math.max(lowTile.maxHp, lowTile.hp)
							lowTile.part.Size = Vector3.new(SaharaConfig.TILE_SIZE, lH, SaharaConfig.TILE_SIZE)
							lowTile.part.Position = Vector3.new(wx, lH * 0.5, wz)
							lowTile.part:SetAttribute("HP", lowTile.hp)
							lowTile.part:SetAttribute("MaxHP", lowTile.maxHp)
							lowTile.part:SetAttribute("OrigHeight", lH)
						else
							local lH = math.max(0.35, transferGrains / SaharaConfig.GRAINS_PER_STUD)
							createSandTile(cell.gx, cell.gz, wx, wz, lH, false, transferGrains)
						end

						refreshCapsAround(bestNeighbor.gx, bestNeighbor.gz)
						refreshCapsAround(cell.gx, cell.gz)
						enqueuePhysicsAround(bestNeighbor.gx, bestNeighbor.gz)
						enqueuePhysicsAround(cell.gx, cell.gz)

						local now = os.clock()
						if now - lastSlideVfxTime >= 0.08 then
							lastSlideVfxTime = now
							remotes.SandSlideVFX:FireAllClients(fromTop, Vector3.new(wx, lowHeight, wz))
						end
					end
				end
			end
		end
	end)
end

return SaharaService
