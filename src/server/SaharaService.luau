--!strict

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LobbyConfig = require(Shared:WaitForChild("Config"):WaitForChild("LobbyConfig"))
local SaharaConfig = require(Shared:WaitForChild("Config"):WaitForChild("SaharaConfig"))
local UpgradeConfig = require(Shared:WaitForChild("Config"):WaitForChild("UpgradeConfig"))
local GlassConfig = require(Shared:WaitForChild("Config"):WaitForChild("GlassConfig"))
local RelicConfig = require(Shared:WaitForChild("Config"):WaitForChild("RelicConfig"))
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
	golden: boolean,
}

export type GlassPanel = {
	id: number,
	sand: number,
	tierId: string,
	rarityId: string,
	value: number,
}

export type SmeltJob = {
	sand: number,
	tierId: string,
}

export type ActiveSmelt = {
	sand: number,
	tierId: string,
	elapsed: number,
	duration: number,
}

export type PlayerState = {
	coins: number,
	carriedGrains: number,
	smeltQueue: { SmeltJob },
	activeSmelt: ActiveSmelt?,
	conveyorPanels: { GlassPanel },
	carriedPanels: { GlassPanel },
	totalGrains: number,
	prestige: number,
	friendCount: number,
	discoveredRelics: { [string]: boolean },
	equippedRelics: { string },
	coinRelicSlots: number,
	robuxRelicSlots: number,
	inSahara: boolean,
	lastScoop: number,
	robuxSmeltMult: number,
	heat: number,
	waterSips: number,
	inShade: boolean,
	hasUmbrella: boolean,
	nextPanelId: number,
	upgrades: { [string]: number },
}

local SaharaService = {}

local remotes: Remotes.RemoteMap
local relicServiceRef: any = nil
local tilesById: { [number]: TileData } = {}
local gridTiles: { [number]: { [number]: TileData? } } = {}
local dunesFolderRef: Folder? = nil
local playerStates: { [Player]: PlayerState } = {}
local totalWorldGrains = 0
local clearedWorldGrains = 0
local computedSpawnPos = SaharaConfig.BASECAMP_SPAWN_POS
local computedShopPos = SaharaConfig.SHOP_STAND_POS
local computedDepositPos = SaharaConfig.SHOP_STAND_POS + Vector3.new(-16.5, 0, -6.5)
local DEPOSIT_ZONE_RADIUS = 7
local gridOriginX = 0
local gridOriginZ = 0
local nextTileId = 1
local shadeZones: { { pos: Vector3, radius: number } } = {}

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

local function getUpgradeLabel(state: PlayerState, key: string): string
	local def = UpgradeConfig.STATS[key]
	local level = state.upgrades[key] or 1
	local entry = def.levels[level] or def.levels[1]
	return entry.label or tostring(entry.value)
end

local function getRobuxSmeltMult(state: PlayerState): number
	return math.max(1, state.robuxSmeltMult)
end

local function getMaxRelicSlots(state: PlayerState): number
	return 1 + math.clamp(state.coinRelicSlots, 0, 3) + math.clamp(state.robuxRelicSlots, 0, 2)
end

local function getRelicTotals(state: PlayerState)
	local carryPct = 0
	local sellPct = 0
	local smeltPct = 0
	local scoopPct = 0
	local walkSpeedPct = 0
	local heatResistPct = 0
	for _, relicId in ipairs(state.equippedRelics) do
		local def = RelicConfig.GetById(relicId)
		if def then
			carryPct += def.bonuses.carryPct or 0
			sellPct += def.bonuses.sellPct or 0
			smeltPct += def.bonuses.smeltPct or 0
			scoopPct += def.bonuses.scoopPct or 0
			walkSpeedPct += def.bonuses.walkSpeedPct or 0
			heatResistPct += def.bonuses.heatResistPct or 0
		end
	end
	return {
		carryPct = carryPct,
		sellPct = sellPct,
		smeltPct = smeltPct,
		scoopPct = scoopPct,
		walkSpeedPct = walkSpeedPct,
		heatResistPct = heatResistPct,
	}
end

local function getEffectiveMaxCarry(state: PlayerState): number
	local base = getUpgradeValue(state, "MaxCarry")
	local totals = getRelicTotals(state)
	return math.max(1, math.round(base * (1 + totals.carryPct)))
end

local function getEffectiveScoopPower(state: PlayerState): number
	local base = getUpgradeValue(state, "GrainsPerScoop")
	local totals = getRelicTotals(state)
	local prestigeBonus = state.prestige * 0.20
	return math.max(1, math.round(base * (1 + prestigeBonus + totals.scoopPct)))
end

local function getEffectiveSmeltMult(state: PlayerState): number
	local base = getUpgradeValue(state, "FurnaceSpeed")
	local totals = getRelicTotals(state)
	local prestigeBonus = state.prestige * 0.25
	return math.max(0.1, base * getRobuxSmeltMult(state) * (1 + prestigeBonus) * (1 + totals.smeltPct))
end

function SaharaService.GetCoinMultiplier(player: Player): number
	local state = playerStates[player]
	if not state then
		return 1
	end
	local prestigeMult = 1 + state.prestige * SaharaConfig.PRESTIGE_BONUS_PER_LEVEL
	local friendMult = 1 + math.min(4, state.friendCount) * 0.15
	local totals = getRelicTotals(state)
	return prestigeMult * friendMult * (1 + totals.sellPct)
end

local function updatePrestigeBadge(player: Player)
	local state = playerStates[player]
	local char = player.Character
	local head = if char then char:FindFirstChild("Head") :: BasePart? else nil
	if not state or not head then
		return
	end
	local existing = head:FindFirstChild("PrestigeBadge")
	if state.prestige <= 0 then
		if existing then
			existing:Destroy()
		end
		return
	end
	local bb: BillboardGui
	if existing and existing:IsA("BillboardGui") then
		bb = existing
	else
		bb = Instance.new("BillboardGui")
		bb.Name = "PrestigeBadge"
		bb.Size = UDim2.fromOffset(100, 28)
		bb.StudsOffset = Vector3.new(0, 2.4, 0)
		bb.MaxDistance = 60
		bb.Parent = head

		local lbl = Instance.new("TextLabel")
		lbl.Name = "Label"
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundColor3 = Color3.fromRGB(48, 28, 12)
		lbl.BackgroundTransparency = 0.2
		lbl.Font = Enum.Font.GothamBlack
		lbl.TextColor3 = Color3.fromRGB(255, 212, 84)
		lbl.TextScaled = true
		lbl.Parent = bb
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = lbl
	end
	local label = bb:FindFirstChild("Label") :: TextLabel?
	if label then
		label.Text = string.format("[P%d]", state.prestige)
	end
end

local function updateUmbrellaVisual(player: Player)
	local state = playerStates[player]
	local char = player.Character
	if not state or not char then
		return
	end
	local existing = char:FindFirstChild("SunUmbrellaModel")
	if existing then
		existing:Destroy()
	end
	if not state.hasUmbrella then
		return
	end
	local torso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	if not torso then
		return
	end

	local model = Instance.new("Model")
	model.Name = "SunUmbrellaModel"
	model.Parent = char

	local function weldPart(size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Material = mat
		p.CanCollide = false
		p.CanQuery = false
		p.Massless = true
		p.CFrame = torso.CFrame * offset
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = torso
		w.Part1 = p
		w.Parent = p
		return p
	end

	weldPart(Vector3.new(0.2, 5.2, 0.2), CFrame.new(0.85, 2.2, 0.35), Color3.fromRGB(132, 86, 48), Enum.Material.Wood)
	weldPart(Vector3.new(5.6, 0.35, 5.6), CFrame.new(0.85, 4.8, 0.35), Color3.fromRGB(245, 92, 66), Enum.Material.Fabric)
	weldPart(Vector3.new(2.8, 0.4, 5.7), CFrame.new(0.85, 4.84, 0.35), Color3.fromRGB(255, 245, 220), Enum.Material.Fabric)
end

local function updateRelicCharmsVisual(player: Player)
	local state = playerStates[player]
	local char = player.Character
	if not state or not char then
		return
	end
	local existing = char:FindFirstChild("EquippedRelicCharms")
	if existing then
		existing:Destroy()
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local totals = getRelicTotals(state)
	if humanoid then
		humanoid.WalkSpeed = 16 * (1 + totals.walkSpeedPct)
	end
	if #state.equippedRelics == 0 then
		return
	end
	local torso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	if not torso then
		return
	end
	local model = Instance.new("Model")
	model.Name = "EquippedRelicCharms"
	model.Parent = char

	local count = #state.equippedRelics
	for i, relicId in ipairs(state.equippedRelics) do
		local def = RelicConfig.GetById(relicId)
		if def then
			local angle = ((i - 1) - (count - 1) * 0.5) * 0.42
			local xOff = math.sin(angle) * 1.4
			local yOff = 0.6 + math.cos(angle) * 0.4
			local p = Instance.new("Part")
			p.Shape = Enum.PartType.Ball
			p.Size = Vector3.new(0.55, 0.55, 0.55)
			p.Color = def.color
			p.Material = Enum.Material.Neon
			p.CanCollide = false
			p.CanQuery = false
			p.Massless = true
			p.CFrame = torso.CFrame * CFrame.new(xOff, yOff, 1.05)
			p.Parent = model
			local w = Instance.new("WeldConstraint")
			w.Part0 = torso
			w.Part1 = p
			w.Parent = p
		end
	end
end

local function updateEquippedTool(player: Player)
	local state = playerStates[player]
	local char = player.Character
	if not state or not char then
		return
	end
	local existing = char:FindFirstChild("EquippedSaharaTool")
	if existing then
		existing:Destroy()
	end

	local lvl = state.upgrades.GrainsPerScoop or 1
	if lvl <= 1 then
		return
	end

	local hand = (char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")) :: BasePart?
	if not hand then
		return
	end

	local toolModel = Instance.new("Model")
	toolModel.Name = "EquippedSaharaTool"
	toolModel.Parent = char

	local function addWeldedPart(size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material): Part
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Material = mat
		p.CanCollide = false
		p.CanQuery = false
		p.Massless = true
		p.CFrame = hand.CFrame * offset
		p.Parent = toolModel
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = p
		weld.Parent = p
		return p
	end

	if lvl == 2 then
		-- Sandbox Shovel
		addWeldedPart(Vector3.new(0.18, 0.18, 1.4), CFrame.new(0, -0.2, -0.55), Color3.fromRGB(235, 92, 72), Enum.Material.Plastic)
		addWeldedPart(Vector3.new(0.55, 0.12, 0.65), CFrame.new(0, -0.2, -1.35), Color3.fromRGB(245, 204, 68), Enum.Material.Plastic)
	elseif lvl == 3 then
		-- Metal Scoop
		addWeldedPart(Vector3.new(0.18, 0.18, 1.5), CFrame.new(0, -0.2, -0.6), Color3.fromRGB(190, 196, 204), Enum.Material.Metal)
		addWeldedPart(Vector3.new(0.65, 0.14, 0.75), CFrame.new(0, -0.2, -1.45), Color3.fromRGB(210, 216, 224), Enum.Material.Metal)
	elseif lvl == 4 then
		-- Garden Trowel
		addWeldedPart(Vector3.new(0.22, 0.22, 0.9), CFrame.new(0, -0.2, -0.4), Color3.fromRGB(132, 86, 48), Enum.Material.Wood)
		addWeldedPart(Vector3.new(0.75, 0.12, 1.0), CFrame.new(0, -0.2, -1.2), Color3.fromRGB(175, 182, 190), Enum.Material.Metal)
	elseif lvl == 5 then
		-- Desert Shovel
		addWeldedPart(Vector3.new(0.22, 0.22, 2.8), CFrame.new(0, -0.2, -1.1), Color3.fromRGB(142, 92, 52), Enum.Material.Wood)
		addWeldedPart(Vector3.new(1.1, 0.14, 1.2), CFrame.new(0, -0.2, -2.7), Color3.fromRGB(224, 178, 72), Enum.Material.Metal)
	elseif lvl == 6 then
		-- Wide Sand Pusher
		addWeldedPart(Vector3.new(0.24, 0.24, 3.0), CFrame.new(0, -0.2, -1.2), Color3.fromRGB(64, 68, 76), Enum.Material.Metal)
		addWeldedPart(Vector3.new(2.2, 0.45, 0.35), CFrame.new(0, -0.2, -2.85), Color3.fromRGB(245, 168, 56), Enum.Material.Metal)
	elseif lvl == 7 then
		-- Handheld Mini-Vac
		addWeldedPart(Vector3.new(0.55, 0.55, 1.5), CFrame.new(0, -0.15, -0.8), Color3.fromRGB(58, 152, 235), Enum.Material.Plastic)
		addWeldedPart(Vector3.new(0.32, 0.32, 1.2), CFrame.new(0, -0.15, -1.9), Color3.fromRGB(82, 86, 94), Enum.Material.Metal)
		addWeldedPart(Vector3.new(0.65, 0.65, 0.25), CFrame.new(0, -0.15, -2.55), Color3.fromRGB(92, 232, 255), Enum.Material.Neon)
	elseif lvl == 8 then
		-- Backpack Turbo Vac
		addWeldedPart(Vector3.new(0.7, 0.7, 2.0), CFrame.new(0, -0.1, -0.95), Color3.fromRGB(48, 128, 225), Enum.Material.Metal)
		addWeldedPart(Vector3.new(0.45, 0.45, 1.7), CFrame.new(0, -0.1, -2.45), Color3.fromRGB(72, 76, 84), Enum.Material.Metal)
		addWeldedPart(Vector3.new(0.95, 0.95, 0.35), CFrame.new(0, -0.1, -3.35), Color3.fromRGB(92, 232, 255), Enum.Material.Neon)
	else
		-- Industrial Dune Vacuum
		addWeldedPart(Vector3.new(0.95, 0.95, 2.4), CFrame.new(0, -0.1, -1.1), Color3.fromRGB(245, 178, 48), Enum.Material.Metal)
		addWeldedPart(Vector3.new(0.58, 0.58, 2.0), CFrame.new(0, -0.1, -2.9), Color3.fromRGB(54, 58, 66), Enum.Material.Metal)
		addWeldedPart(Vector3.new(1.35, 1.35, 0.42), CFrame.new(0, -0.1, -4.0), Color3.fromRGB(115, 245, 255), Enum.Material.Neon)
	end
end

local function updateCarryContainerVisual(player: Player)
	local state = playerStates[player]
	local char = player.Character
	if not state or not char then
		return
	end
	local existing = char:FindFirstChild("CarryContainerModel")
	if existing then
		existing:Destroy()
	end

	local lvl = state.upgrades.MaxCarry or 1
	if lvl <= 1 then
		return
	end
	local torso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	if not torso then
		return
	end

	local model = Instance.new("Model")
	model.Name = "CarryContainerModel"
	model.Parent = char

	local function weldPart(size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?): Part
		local p = Instance.new("Part")
		p.Size = size
		p.Color = color
		p.Material = mat
		if shape then
			p.Shape = shape
		end
		p.CanCollide = false
		p.CanQuery = false
		p.Massless = true
		p.CFrame = torso.CFrame * offset
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = torso
		w.Part1 = p
		w.Parent = p
		return p
	end

	local fillRatio = math.clamp(state.carriedGrains / math.max(1, getEffectiveMaxCarry(state)), 0, 1)

	if lvl <= 3 then
		-- Bucket on left hip
		local bucketColor = if lvl == 2 then Color3.fromRGB(225, 86, 66) else Color3.fromRGB(172, 180, 190)
		weldPart(Vector3.new(1.1, 1.2, 1.1), CFrame.new(-1.35, -0.5, 0), bucketColor, Enum.Material.Metal, Enum.PartType.Cylinder)
		if fillRatio > 0 then
			weldPart(Vector3.new(0.85, 0.25 + fillRatio * 0.7, 0.85), CFrame.new(-1.35, -0.45 + fillRatio * 0.35, 0), Color3.fromRGB(235, 200, 118), Enum.Material.Sand)
		end
	elseif lvl <= 5 then
		-- Sand Sack(s) on back
		weldPart(Vector3.new(1.2, 1.6, 0.9), CFrame.new(lvl == 5 and -0.55 or 0, 0, 1.0), Color3.fromRGB(186, 152, 102), Enum.Material.Fabric)
		if lvl == 5 then
			weldPart(Vector3.new(1.2, 1.6, 0.9), CFrame.new(0.55, 0, 1.0), Color3.fromRGB(174, 140, 92), Enum.Material.Fabric)
		end
	else
		-- 5-Sack Roller Cart trailing behind player
		local cartColor = if lvl == 6 then Color3.fromRGB(72, 78, 88) elseif lvl == 7 then Color3.fromRGB(58, 138, 224) else Color3.fromRGB(235, 178, 52)
		weldPart(Vector3.new(3.6, 0.25, 4.4), CFrame.new(0, -1.7, 3.6), cartColor, Enum.Material.Metal)
		weldPart(Vector3.new(0.25, 0.25, 2.8), CFrame.new(0, -1.2, 1.6), Color3.fromRGB(92, 96, 104), Enum.Material.Metal)
		for _, wOff in ipairs({ Vector3.new(-1.8, -2.0, 2.2), Vector3.new(1.8, -2.0, 2.2), Vector3.new(-1.8, -2.0, 5.0), Vector3.new(1.8, -2.0, 5.0) }) do
			weldPart(Vector3.new(0.4, 0.8, 0.8), CFrame.new(wOff), Color3.fromRGB(32, 32, 36), Enum.Material.Plastic, Enum.PartType.Cylinder)
		end
		local visibleSacks = math.ceil(fillRatio * 5)
		for sIdx = 1, visibleSacks do
			local zOff = 2.0 + (sIdx - 1) * 0.78
			weldPart(Vector3.new(2.6, 0.75, 0.65), CFrame.new(0, -1.2, zOff), Color3.fromRGB(196, 162, 108), Enum.Material.Fabric)
		end
	end
end

local function pushPlayerStats(player: Player)
	local state = playerStates[player]
	if not state then
		return
	end
	local activeInfo: { tierId: string, remaining: number, duration: number }? = nil
	if state.activeSmelt then
		activeInfo = {
			tierId = state.activeSmelt.tierId,
			remaining = math.max(0, state.activeSmelt.duration - state.activeSmelt.elapsed),
			duration = state.activeSmelt.duration,
		}
	end
	remotes.PlayerStatsUpdated:FireClient(player, {
		coins = state.coins,
		carriedGrains = state.carriedGrains,
		carriedPanels = state.carriedPanels,
		conveyorPanels = state.conveyorPanels,
		smeltQueueCount = #state.smeltQueue,
		activeSmelt = activeInfo,
		conveyorFull = #state.conveyorPanels >= GlassConfig.MAX_CONVEYOR_PANELS,
		robuxSmeltMult = getRobuxSmeltMult(state),
		totalGrains = state.totalGrains,
		prestige = state.prestige,
		friendBonusPct = math.min(4, state.friendCount) * 15,
		coinMult = SaharaService.GetCoinMultiplier(player),
		discoveredRelics = state.discoveredRelics,
		equippedRelics = state.equippedRelics,
		coinRelicSlots = state.coinRelicSlots,
		robuxRelicSlots = state.robuxRelicSlots,
		maxRelicSlots = getMaxRelicSlots(state),
		effectiveMaxCarry = getEffectiveMaxCarry(state),
		effectiveScoopPower = getEffectiveScoopPower(state),
		toolName = getUpgradeLabel(state, "GrainsPerScoop"),
		containerName = getUpgradeLabel(state, "MaxCarry"),
		heat = state.heat,
		waterSips = state.waterSips,
		maxWaterSips = getUpgradeValue(state, "WaterCanteen"),
		inShade = state.inShade,
		hasUmbrella = state.hasUmbrella,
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

local function buildStallFrame(parent: Folder, name: string, pos: Vector3, stripeA: Color3, stripeB: Color3, signText: string, signColor: Color3): Part
	local stall = Instance.new("Folder")
	stall.Name = name
	stall.Parent = parent

	local counter = makePart({
		name = "Counter",
		size = Vector3.new(8.5, 3.2, 4.2),
		position = pos + Vector3.new(0, 1.6, 0),
		color = Color3.fromRGB(132, 86, 48),
		material = Enum.Material.WoodPlanks,
		parent = stall,
	})
	makePart({
		name = "CounterTop",
		size = Vector3.new(9.1, 0.4, 4.8),
		position = pos + Vector3.new(0, 3.4, 0),
		color = Color3.fromRGB(178, 128, 76),
		material = Enum.Material.Wood,
		parent = stall,
	})
	for i, offset in ipairs({
		Vector3.new(-3.9, 5.2, -1.7),
		Vector3.new(3.9, 5.2, -1.7),
		Vector3.new(-3.9, 5.2, 1.7),
		Vector3.new(3.9, 5.2, 1.7),
	}) do
		makePart({
			name = "Post_" .. tostring(i),
			size = Vector3.new(0.5, 7, 0.5),
			position = pos + offset,
			color = Color3.fromRGB(110, 72, 40),
			material = Enum.Material.Wood,
			parent = stall,
		})
	end
	for i, col in ipairs({ stripeA, stripeB, stripeA, stripeB }) do
		local xOff = -3.3 + (i - 1) * 2.2
		makePart({
			name = "Canopy_" .. tostring(i),
			size = Vector3.new(2.2, 0.45, 5.6),
			position = pos + Vector3.new(xOff, 8.9, 0),
			color = col,
			material = Enum.Material.Fabric,
			parent = stall,
		})
	end
	local signPart = makePart({
		name = "StallSign",
		size = Vector3.new(8.2, 1.6, 0.3),
		position = pos + Vector3.new(0, 7.6, -1.9),
		color = Color3.fromRGB(40, 32, 24),
		material = Enum.Material.Wood,
		parent = stall,
	})
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.Parent = signPart
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBlack
		label.Text = signText
		label.TextColor3 = signColor
		label.TextScaled = true
		label.Parent = gui
	end
	local light = Instance.new("PointLight")
	light.Color = signColor
	light.Brightness = 2
	light.Range = 22
	light.Parent = counter
	return counter
end

local function buildShopStand(basecampFolder: Folder, standPos: Vector3)
	local standFolder = Instance.new("Folder")
	standFolder.Name = "ShopStand"
	standFolder.Parent = basecampFolder

	-- STALL 1: Glass Market Stall (Separate Selling Stall)
	local marketPos = standPos + Vector3.new(-1, 0, 0)
	buildStallFrame(
		standFolder,
		"GlassMarketStall",
		marketPos,
		Color3.fromRGB(52, 186, 214),
		Color3.fromRGB(250, 240, 215),
		"GLASS MARKET — SELL GLASS [E]",
		Color3.fromRGB(128, 245, 255)
	)
	-- Decorative tinted glass display panes on Market counter
	makePart({ name = "DisplayPaneA", size = Vector3.new(1.3, 1.1, 0.2), position = marketPos + Vector3.new(2.2, 4.15, 0.5), color = Color3.fromRGB(92, 235, 148), material = Enum.Material.Glass, parent = standFolder })
	makePart({ name = "DisplayPaneB", size = Vector3.new(1.3, 1.4, 0.2), position = marketPos + Vector3.new(3.2, 4.3, -0.3), color = Color3.fromRGB(186, 108, 255), material = Enum.Material.Glass, parent = standFolder })

	local sellTray = makePart({
		name = "SellTray",
		size = Vector3.new(2.8, 0.3, 1.8),
		position = marketPos + Vector3.new(-1.2, 3.7, 0),
		color = Color3.fromRGB(92, 232, 255),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = standFolder,
	})
	local sellPrompt = Instance.new("ProximityPrompt")
	sellPrompt.Name = "SellGlassPrompt"
	sellPrompt.KeyboardKeyCode = Enum.KeyCode.E
	sellPrompt.ActionText = "Sell Glass Panels"
	sellPrompt.ObjectText = "Glass Market"
	sellPrompt.HoldDuration = 0
	sellPrompt.MaxActivationDistance = 10
	sellPrompt.RequiresLineOfSight = false
	sellPrompt.Parent = sellTray

	sellPrompt.Triggered:Connect(function(player: Player)
		local state = playerStates[player]
		if state and state.inSahara and #state.carriedPanels > 0 then
			local totalValue = 0
			for _, panel in ipairs(state.carriedPanels) do
				totalValue += panel.value
			end
			local mult = SaharaService.GetCoinMultiplier(player)
			state.coins += math.max(1, math.round(totalValue * mult))
			table.clear(state.carriedPanels)
			pushPlayerStats(player)
		end
	end)

	-- STALL 2: Tool & Upgrade Shop Stall (Separate Upgrade Stall)
	local upgradeStallPos = standPos + Vector3.new(12, 0, 0)
	buildStallFrame(
		standFolder,
		"UpgradeShopStall",
		upgradeStallPos,
		Color3.fromRGB(230, 88, 62),
		Color3.fromRGB(250, 240, 215),
		"TOOL & UPGRADE SHOP — [E]",
		Color3.fromRGB(255, 224, 128)
	)
	-- Decorative miniature shovel prop on Upgrade counter
	makePart({ name = "PropHandle", size = Vector3.new(0.2, 0.2, 2.0), position = upgradeStallPos + Vector3.new(-2.4, 3.85, 0), color = Color3.fromRGB(132, 86, 48), material = Enum.Material.Wood, parent = standFolder })
	makePart({ name = "PropBlade", size = Vector3.new(0.8, 0.15, 0.9), position = upgradeStallPos + Vector3.new(-2.4, 3.85, -1.2), color = Color3.fromRGB(245, 198, 72), material = Enum.Material.Metal, parent = standFolder })

	local upgradePad = makePart({
		name = "UpgradeCounterPad",
		size = Vector3.new(2.8, 0.3, 1.8),
		position = upgradeStallPos + Vector3.new(1.2, 3.7, 0),
		color = Color3.fromRGB(245, 198, 72),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = standFolder,
	})
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenShopPrompt"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.ActionText = "Open Upgrades & Store"
	prompt.ObjectText = "Tool & Upgrade Shop"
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

	-- Conveyor Belt connecting Sahara Furnace (-17) to Glass Market Stall (-3)
	local conveyorFolder = Instance.new("Folder")
	conveyorFolder.Name = "ConveyorBelt"
	conveyorFolder.Parent = standFolder

	local beltFrame = makePart({
		name = "BeltFrame",
		size = Vector3.new(12.6, 1.1, 3.4),
		position = standPos + Vector3.new(-10.0, 0.55, 0),
		color = Color3.fromRGB(54, 58, 64),
		material = Enum.Material.Metal,
		parent = conveyorFolder,
	})
	makePart({
		name = "BeltSurface",
		size = Vector3.new(12.2, 0.16, 2.5),
		position = standPos + Vector3.new(-10.0, 1.16, 0),
		color = Color3.fromRGB(36, 38, 42),
		material = Enum.Material.DiamondPlate,
		parent = conveyorFolder,
	})
	makePart({ name = "RailNorth", size = Vector3.new(12.6, 0.45, 0.25), position = standPos + Vector3.new(-10.0, 1.32, -1.55), color = Color3.fromRGB(235, 178, 56), material = Enum.Material.Metal, parent = conveyorFolder })
	makePart({ name = "RailSouth", size = Vector3.new(12.6, 0.45, 0.25), position = standPos + Vector3.new(-10.0, 1.32, 1.55), color = Color3.fromRGB(235, 178, 56), material = Enum.Material.Metal, parent = conveyorFolder })

	for slotIdx = 1, GlassConfig.MAX_CONVEYOR_PANELS do
		local slotX = -14.7 + (slotIdx - 1) * 2.35
		makePart({
			name = "ConveyorSlot_" .. tostring(slotIdx),
			size = Vector3.new(1.9, 0.08, 2.1),
			position = standPos + Vector3.new(slotX, 1.26, 0),
			color = Color3.fromRGB(78, 180, 210),
			material = Enum.Material.Neon,
			canCollide = false,
			parent = conveyorFolder,
		})
	end

	local collectPrompt = Instance.new("ProximityPrompt")
	collectPrompt.Name = "CollectConveyorPrompt"
	collectPrompt.KeyboardKeyCode = Enum.KeyCode.E
	collectPrompt.ActionText = "Collect Glass Panels"
	collectPrompt.ObjectText = "Conveyor (Max 5)"
	collectPrompt.HoldDuration = 0
	collectPrompt.MaxActivationDistance = 12
	collectPrompt.RequiresLineOfSight = false
	collectPrompt.Parent = beltFrame

	collectPrompt.Triggered:Connect(function(player: Player)
		local state = playerStates[player]
		if state and state.inSahara and #state.conveyorPanels > 0 then
			for _, panel in ipairs(state.conveyorPanels) do
				table.insert(state.carriedPanels, panel)
			end
			table.clear(state.conveyorPanels)
			pushPlayerStats(player)
		end
	end)

	-- Upgraded Sahara Furnace at (-17, 0, 0)
	local furnacePos = standPos + Vector3.new(-17.5, 0, 0)
	local furnaceFolder = Instance.new("Folder")
	furnaceFolder.Name = "SaharaFurnace"
	furnaceFolder.Parent = standFolder

	local kilnBase = makePart({
		name = "KilnBase",
		size = Vector3.new(6.2, 4.8, 6.2),
		position = furnacePos + Vector3.new(0, 2.4, 0),
		color = Color3.fromRGB(64, 56, 52),
		material = Enum.Material.Slate,
		parent = furnaceFolder,
	})
	makePart({
		name = "IronBandLower",
		size = Vector3.new(6.5, 0.4, 6.5),
		position = furnacePos + Vector3.new(0, 1.0, 0),
		color = Color3.fromRGB(42, 44, 48),
		material = Enum.Material.Metal,
		parent = furnaceFolder,
	})
	makePart({
		name = "IronBandUpper",
		size = Vector3.new(6.5, 0.4, 6.5),
		position = furnacePos + Vector3.new(0, 4.2, 0),
		color = Color3.fromRGB(42, 44, 48),
		material = Enum.Material.Metal,
		parent = furnaceFolder,
	})
	makePart({
		name = "KilnCap",
		size = Vector3.new(4.8, 1.4, 4.8),
		position = furnacePos + Vector3.new(0, 5.5, 0),
		color = Color3.fromRGB(76, 66, 60),
		material = Enum.Material.Slate,
		parent = furnaceFolder,
	})
	makePart({
		name = "KilnChimney",
		size = Vector3.new(2.4, 4.6, 2.4),
		position = furnacePos + Vector3.new(0, 8.5, 0),
		color = Color3.fromRGB(48, 44, 42),
		material = Enum.Material.Metal,
		parent = furnaceFolder,
	})
	local fireChamber = makePart({
		name = "FireChamber",
		size = Vector3.new(3.0, 2.4, 0.5),
		position = furnacePos + Vector3.new(0, 1.8, -3.0),
		color = Color3.fromRGB(255, 118, 36),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = furnaceFolder,
	})
	local furnaceLight = Instance.new("PointLight")
	furnaceLight.Color = Color3.fromRGB(255, 138, 48)
	furnaceLight.Brightness = 2.8
	furnaceLight.Range = 24
	furnaceLight.Parent = fireChamber

	local embers = Instance.new("ParticleEmitter")
	embers.Color = ColorSequence.new(Color3.fromRGB(255, 160, 45))
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.4),
		NumberSequenceKeypoint.new(1, 0),
	})
	embers.Lifetime = NumberRange.new(0.8, 1.5)
	embers.Rate = 14
	embers.Speed = NumberRange.new(2, 6)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.Parent = fireChamber

	local furnaceBillboard = Instance.new("BillboardGui")
	furnaceBillboard.Size = UDim2.fromOffset(250, 54)
	furnaceBillboard.StudsOffset = Vector3.new(0, 9.5, 0)
	furnaceBillboard.MaxDistance = 70
	furnaceBillboard.Parent = kilnBase
	local furnaceLabel = Instance.new("TextLabel")
	furnaceLabel.Size = UDim2.fromScale(1, 1)
	furnaceLabel.BackgroundColor3 = Color3.fromRGB(24, 20, 16)
	furnaceLabel.BackgroundTransparency = 0.2
	furnaceLabel.Font = Enum.Font.GothamBlack
	furnaceLabel.Text = "SAHARA FURNACE — [E] DEPOSIT"
	furnaceLabel.TextColor3 = Color3.fromRGB(255, 186, 92)
	furnaceLabel.TextScaled = true
	furnaceLabel.Parent = furnaceBillboard

	local furnacePrompt = Instance.new("ProximityPrompt")
	furnacePrompt.Name = "FurnacePrompt"
	furnacePrompt.KeyboardKeyCode = Enum.KeyCode.E
	furnacePrompt.ActionText = "Deposit Sand Batch"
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
		if state.carriedGrains > 0 then
			local sandAmount = state.carriedGrains
			state.carriedGrains = 0
			local tier = GlassConfig.GetTierForSand(sandAmount)
			table.insert(state.smeltQueue, {
				sand = sandAmount,
				tierId = tier.id,
			})
			updateCarryContainerVisual(player)
			pushPlayerStats(player)
		end
	end)

	-- Clearly Marked Auto-Deposit Zone in front of Sahara Furnace
	computedDepositPos = furnacePos + Vector3.new(0, 0, -7.2)
	local depPad = makePart({
		name = "DepositZonePad",
		size = Vector3.new(8.5, 0.25, 8.5),
		position = computedDepositPos + Vector3.new(0, 0.14, 0),
		color = Color3.fromRGB(255, 188, 56),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = furnaceFolder,
	})
	for _, bOff in ipairs({ Vector3.new(-4, 1.2, -4), Vector3.new(4, 1.2, -4), Vector3.new(-4, 1.2, 4), Vector3.new(4, 1.2, 4) }) do
		makePart({
			name = "DepositBollard",
			size = Vector3.new(0.45, 2.4, 0.45),
			position = computedDepositPos + bOff,
			color = Color3.fromRGB(255, 214, 72),
			material = Enum.Material.Neon,
			canCollide = false,
			parent = furnaceFolder,
		})
	end
	local depMotes = Instance.new("ParticleEmitter")
	depMotes.Color = ColorSequence.new(Color3.fromRGB(255, 224, 96))
	depMotes.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) })
	depMotes.Lifetime = NumberRange.new(1.0, 1.6)
	depMotes.Rate = 10
	depMotes.Speed = NumberRange.new(2, 4)
	depMotes.EmissionDirection = Enum.NormalId.Top
	depMotes.Parent = depPad

	local depSign = makePart({
		name = "DepositZoneSign",
		size = Vector3.new(8.8, 1.8, 0.3),
		position = computedDepositPos + Vector3.new(0, 5.4, -4.0),
		color = Color3.fromRGB(36, 28, 20),
		material = Enum.Material.Wood,
		parent = furnaceFolder,
	})
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.Parent = depSign
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.Text = "AUTO-DEPOSIT ZONE — BRING BUCKET / SACK / ROLLER HERE"
		lbl.TextColor3 = Color3.fromRGB(255, 224, 110)
		lbl.TextScaled = true
		lbl.Parent = gui
	end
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
	local isGolden = (not isProtected) and (math.random() < 0.04)
	local sandColor = if isProtected
		then Color3.fromRGB(214, 178, 114)
		elseif isGolden then Color3.fromRGB(255, 212, 68)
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
	part:SetAttribute("Golden", isGolden)

	if isGolden then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 236, 120))
		sparkle.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkle.Lifetime = NumberRange.new(0.6, 1.2)
		sparkle.Rate = 6
		sparkle.Speed = NumberRange.new(1, 3)
		sparkle.EmissionDirection = Enum.NormalId.Top
		sparkle.Parent = part
	end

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
		golden = isGolden,
	}
	tilesById[id] = tileData
	gridTiles[gx][gz] = tileData
	return tileData
end

local function buildOasis(parent: Folder, oasisPos: Vector3, index: number)
	local folder = Instance.new("Folder")
	folder.Name = "Oasis_" .. tostring(index)
	folder.Parent = parent

	-- Turquoise water pool
	makePart({
		name = "OasisPool",
		size = Vector3.new(12, 0.4, 10),
		position = oasisPos + Vector3.new(0, 0.2, 0),
		color = Color3.fromRGB(52, 204, 218),
		material = Enum.Material.Glass,
		canCollide = false,
		parent = folder,
	})

	-- Shaded Bedouin canopy
	local canopyPos = oasisPos + Vector3.new(8, 0, 0)
	for _, off in ipairs({ Vector3.new(-3, 3.5, -3), Vector3.new(3, 3.5, -3), Vector3.new(-3, 3.5, 3), Vector3.new(3, 3.5, 3) }) do
		makePart({
			name = "TentPost",
			size = Vector3.new(0.4, 7, 0.4),
			position = canopyPos + off,
			color = Color3.fromRGB(115, 76, 44),
			material = Enum.Material.Wood,
			parent = folder,
		})
	end
	makePart({
		name = "ShadeCanopy",
		size = Vector3.new(7.4, 0.4, 7.4),
		position = canopyPos + Vector3.new(0, 7.1, 0),
		color = Color3.fromRGB(224, 168, 86),
		material = Enum.Material.Fabric,
		parent = folder,
	})

	-- 3 Palm Trees
	local treeOffsets = {
		Vector3.new(-8, 0, -5),
		Vector3.new(-7, 0, 6),
		Vector3.new(5, 0, -8),
	}
	for tIdx, tOff in ipairs(treeOffsets) do
		local tBase = oasisPos + tOff
		makePart({
			name = "PalmTrunk_" .. tostring(tIdx),
			size = Vector3.new(1.1, 11, 1.1),
			position = tBase + Vector3.new(0, 5.5, 0),
			color = Color3.fromRGB(122, 84, 50),
			material = Enum.Material.Wood,
			parent = folder,
		})
		makePart({
			name = "PalmLeavesA_" .. tostring(tIdx),
			size = Vector3.new(8.5, 0.8, 3.2),
			position = tBase + Vector3.new(0, 11.2, 0),
			color = Color3.fromRGB(68, 164, 72),
			material = Enum.Material.Grass,
			parent = folder,
		})
		makePart({
			name = "PalmLeavesB_" .. tostring(tIdx),
			size = Vector3.new(3.2, 0.8, 8.5),
			position = tBase + Vector3.new(0, 11.2, 0),
			color = Color3.fromRGB(78, 178, 82),
			material = Enum.Material.Grass,
			parent = folder,
		})
	end

	local sign = makePart({
		name = "OasisSign",
		size = Vector3.new(8, 1.8, 0.4),
		position = canopyPos + Vector3.new(0, 5.8, -3.5),
		color = Color3.fromRGB(44, 34, 24),
		material = Enum.Material.Wood,
		parent = folder,
	})
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.Parent = sign
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.Text = "SHADE OASIS — COOL & REFILL WATER"
		lbl.TextColor3 = Color3.fromRGB(128, 245, 255)
		lbl.TextScaled = true
		lbl.Parent = gui
	end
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
	table.clear(shadeZones)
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
	table.insert(shadeZones, { pos = computedShopPos, radius = SaharaConfig.SHOP_PROTECT_RADIUS + 2 })

	local oasisData: { { pos: Vector3, baseY: number } } = {}
	for _, off in ipairs(SaharaConfig.OASIS_OFFSETS) do
		local ox = center.X + off.X
		local oz = center.Z + off.Z
		local ogx = math.clamp(math.round((ox - startX) / SaharaConfig.TILE_SIZE), 0, SaharaConfig.GRID_X - 1)
		local ogz = math.clamp(math.round((oz - startZ) / SaharaConfig.TILE_SIZE), 0, SaharaConfig.GRID_Z - 1)
		local oBaseY = computeRawDuneHeight(ogx, ogz)
		local oPos = Vector3.new(ox, oBaseY, oz)
		table.insert(oasisData, { pos = oPos, baseY = oBaseY })
		table.insert(shadeZones, { pos = oPos, radius = SaharaConfig.OASIS_SHADE_RADIUS })
	end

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
			local flatY: number? = if isProtected then shopBaseY else nil

			if not isProtected then
				for _, od in ipairs(oasisData) do
					local odx = wx - od.pos.X
					local odz = wz - od.pos.Z
					if math.sqrt(odx * odx + odz * odz) <= SaharaConfig.OASIS_SHADE_RADIUS then
						isProtected = true
						flatY = od.baseY
						break
					end
				end
			end

			local height = if flatY then flatY else computeRawDuneHeight(gx, gz)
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
	for idx, od in ipairs(oasisData) do
		buildOasis(basecampFolder, od.pos, idx)
	end
	if relicServiceRef then
		relicServiceRef.SpawnRelicsForMap(mapFolder, gridTiles)
	end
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
	if relicServiceRef then
		relicServiceRef.OnTileHeightChanged(tile.gx, tile.gz, tile.height)
	end

	return taken
end

function SaharaService.ApplySavedData(player: Player, data: { [string]: any })
	local state = playerStates[player]
	if not state then
		return
	end
	state.coins = data.coins or state.coins
	state.totalGrains = data.totalGrains or state.totalGrains
	state.prestige = data.prestige or state.prestige
	if typeof(data.upgrades) == "table" then
		for k, v in pairs(data.upgrades) do
			if UpgradeConfig.STATS[k] and typeof(v) == "number" then
				state.upgrades[k] = math.clamp(v, 1, #UpgradeConfig.STATS[k].levels)
			end
		end
	end
	if typeof(data.discoveredRelics) == "table" then
		state.discoveredRelics = data.discoveredRelics
	end
	if typeof(data.equippedRelics) == "table" then
		state.equippedRelics = data.equippedRelics
	end
	state.coinRelicSlots = math.clamp(data.coinRelicSlots or 0, 0, 3)
	updatePrestigeBadge(player)
	updateEquippedTool(player)
	updateCarryContainerVisual(player)
	updateRelicCharmsVisual(player)
	pushPlayerStats(player)
end

function SaharaService.ExportPlayerData(player: Player): { [string]: any }?
	local state = playerStates[player]
	if not state then
		return nil
	end
	return {
		coins = state.coins,
		totalGrains = state.totalGrains,
		prestige = state.prestige,
		upgrades = state.upgrades,
		discoveredRelics = state.discoveredRelics,
		equippedRelics = state.equippedRelics,
		coinRelicSlots = state.coinRelicSlots,
	}
end

function SaharaService.GetPlayerState(player: Player): PlayerState?
	return playerStates[player]
end

function SaharaService.PushPlayerStats(player: Player)
	pushPlayerStats(player)
end

function SaharaService.AddCoins(player: Player, amount: number)
	local state = playerStates[player]
	if state and amount > 0 then
		state.coins += math.round(amount)
		pushPlayerStats(player)
	end
end

function SaharaService.SetHasUmbrella(player: Player, owned: boolean)
	local state = playerStates[player]
	if state then
		state.hasUmbrella = owned
		if owned then
			state.heat = 0
			state.inShade = true
		end
		updateUmbrellaVisual(player)
		pushPlayerStats(player)
	end
end

function SaharaService.SetRobuxRelicSlots(player: Player, slots: number)
	local state = playerStates[player]
	if state then
		state.robuxRelicSlots = math.clamp(slots, 0, 2)
		pushPlayerStats(player)
	end
end

function SaharaService.SetSmeltBoostMultiplier(player: Player, mult: number)
	local state = playerStates[player]
	if state then
		state.robuxSmeltMult = math.max(1, mult)
		if state.activeSmelt then
			local speedMult = getEffectiveSmeltMult(state)
			local newDur = GlassConfig.GetBaseMeltTime(state.activeSmelt.sand) / speedMult
			local ratio = math.clamp(state.activeSmelt.elapsed / math.max(0.01, state.activeSmelt.duration), 0, 1)
			state.activeSmelt.duration = newDur
			state.activeSmelt.elapsed = ratio * newDur
		end
		pushPlayerStats(player)
	end
end

function SaharaService.SetRelicService(relicService: any)
	relicServiceRef = relicService
	local mapFolder = Workspace:FindFirstChild("SaharaMap")
	if mapFolder and mapFolder:IsA("Folder") then
		relicServiceRef.SpawnRelicsForMap(mapFolder, gridTiles)
	end
end

function SaharaService.GetShopPosition(): Vector3
	return computedShopPos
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
		player.CharacterAdded:Connect(function(char: Model)
			task.wait(0.2)
			updatePrestigeBadge(player)
			updateEquippedTool(player)
			updateCarryContainerVisual(player)
			updateUmbrellaVisual(player)
			updateRelicCharmsVisual(player)
			local st = playerStates[player]
			if st and st.inSahara then
				char:PivotTo(CFrame.new(computedSpawnPos))
			end
		end)
		if not playerStates[player] then
			playerStates[player] = {
				coins = 0,
				carriedGrains = 0,
				smeltQueue = {},
				activeSmelt = nil,
				conveyorPanels = {},
				carriedPanels = {},
				totalGrains = 0,
				prestige = 0,
				friendCount = 0,
				discoveredRelics = {},
				equippedRelics = {},
				coinRelicSlots = 0,
				robuxRelicSlots = 0,
				inSahara = false,
				lastScoop = 0,
				robuxSmeltMult = 1,
				heat = 0,
				waterSips = 0,
				inShade = true,
				hasUmbrella = false,
				nextPanelId = 1,
				upgrades = {
					GrainsPerScoop = 1,
					MaxCarry = 1,
					FurnaceSpeed = 1,
					FurnaceTier = 1,
					GlassValue = 1,
					ScoopRadius = 1,
					ScoopCooldown = 1,
					WaterCanteen = 1,
				},
			}
		end
		task.defer(function()
			pushPlayerStats(player)
			pushSaharaProgress(player)
		end)
	end

	local function recomputeAllFriends()
		local all = Players:GetPlayers()
		for _, p in ipairs(all) do
			local st = playerStates[p]
			if st then
				local count = 0
				for _, other in ipairs(all) do
					if other ~= p then
						local ok, isFriend = pcall(function()
							return p:IsFriendsWith(other.UserId)
						end)
						if ok and isFriend then
							count += 1
						end
					end
				end
				st.friendCount = count
				pushPlayerStats(p)
			end
		end
	end

	for _, p in ipairs(Players:GetPlayers()) do
		initPlayer(p)
	end
	task.spawn(recomputeAllFriends)
	Players.PlayerAdded:Connect(function(p: Player)
		initPlayer(p)
		task.spawn(recomputeAllFriends)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		playerStates[player] = nil
		task.defer(recomputeAllFriends)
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

		local maxCarry = getEffectiveMaxCarry(state)
		local remainingSpace = maxCarry - state.carriedGrains
		if remainingSpace <= 0 then
			return
		end

		state.lastScoop = now
		local power = getEffectiveScoopPower(state)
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
			if target.golden then
				state.coins += math.max(1, math.round(3 * SaharaService.GetCoinMultiplier(player)))
			end
			updateCarryContainerVisual(player)
			pushPlayerStats(player)
			pushSaharaProgress(nil)

			if totalWorldGrains > 0 and clearedWorldGrains >= totalWorldGrains then
				buildSaharaWorld()
				pushSaharaProgress(nil)
				for p, pState in pairs(playerStates) do
					if pState.inSahara then
						local bonus = math.round(500 * SaharaService.GetCoinMultiplier(p))
						pState.coins += bonus
						remotes.SandstormVFX:FireClient(p)
						remotes.NotifyToast:FireClient(p, string.format("100%% CLEARED! Sandstorm refilled the Sahara (+%d Coins)!", bonus))
						pushPlayerStats(p)
					end
				end
			end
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
		if key == "GrainsPerScoop" then
			updateEquippedTool(player)
		elseif key == "MaxCarry" then
			updateCarryContainerVisual(player)
		end
		pushPlayerStats(player)
	end)

	remotes.TriggerPrestige.OnServerEvent:Connect(function(player: Player)
		local state = playerStates[player]
		if not state or not state.inSahara then
			return
		end
		local cost = SaharaConfig.GetPrestigeCost(state.prestige)
		if state.coins < cost then
			return
		end
		state.coins = 0
		state.carriedGrains = 0
		table.clear(state.carriedPanels)
		table.clear(state.smeltQueue)
		state.activeSmelt = nil
		table.clear(state.conveyorPanels)
		for key, _ in pairs(state.upgrades) do
			state.upgrades[key] = 1
		end
		state.prestige += 1
		updatePrestigeBadge(player)
		updateEquippedTool(player)
		updateCarryContainerVisual(player)
		pushPlayerStats(player)
		remotes.SandstormVFX:FireClient(player)
		remotes.NotifyToast:FireClient(player, string.format("SANDSTORM PRESTIGE [P%d]! Permanent %.1fx Cash!", state.prestige, SaharaService.GetCoinMultiplier(player)))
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

	remotes.EquipRelic.OnServerEvent:Connect(function(player: Player, relicId: any)
		if typeof(relicId) ~= "string" then
			return
		end
		local state = playerStates[player]
		if not state or not state.inSahara or not state.discoveredRelics[relicId] then
			return
		end
		for _, eq in ipairs(state.equippedRelics) do
			if eq == relicId then
				return
			end
		end
		if #state.equippedRelics >= getMaxRelicSlots(state) then
			remotes.NotifyToast:FireClient(player, "All Relic slots full! Unlock more slots in the Relics menu.")
			return
		end
		table.insert(state.equippedRelics, relicId)
		updateRelicCharmsVisual(player)
		pushPlayerStats(player)
	end)

	remotes.UnequipRelic.OnServerEvent:Connect(function(player: Player, relicId: any)
		if typeof(relicId) ~= "string" then
			return
		end
		local state = playerStates[player]
		if not state then
			return
		end
		for i, eq in ipairs(state.equippedRelics) do
			if eq == relicId then
				table.remove(state.equippedRelics, i)
				updateRelicCharmsVisual(player)
				pushPlayerStats(player)
				return
			end
		end
	end)

	remotes.UnlockRelicSlot.OnServerEvent:Connect(function(player: Player)
		local state = playerStates[player]
		if not state or not state.inSahara then
			return
		end
		local nextIdx = state.coinRelicSlots + 1
		local cost = RelicConfig.COIN_SLOT_COSTS[nextIdx]
		if not cost then
			remotes.NotifyToast:FireClient(player, "Max Coin slots unlocked! Last 2 slots are Robux VIP.")
			return
		end
		if state.coins < cost then
			return
		end
		state.coins -= cost
		state.coinRelicSlots += 1
		pushPlayerStats(player)
		remotes.NotifyToast:FireClient(player, string.format("Unlocked Relic Slot #%d!", getMaxRelicSlots(state)))
	end)

	remotes.DrinkWater.OnServerEvent:Connect(function(player: Player)
		local state = playerStates[player]
		if not state or not state.inSahara then
			return
		end
		if state.waterSips > 0 and state.heat > 0 then
			state.waterSips -= 1
			state.heat = math.max(0, state.heat - SaharaConfig.WATER_COOL_AMOUNT)
			pushPlayerStats(player)
		elseif state.waterSips <= 0 then
			remotes.NotifyToast:FireClient(player, "Canteen empty! Visit Basecamp or a Shade Oasis to refill.")
		end
	end)

	-- Heat / Shade survival loop
	task.spawn(function()
		while true do
			task.wait(0.25)
			for player, state in pairs(playerStates) do
				if not state.inSahara then
					continue
				end
				local char = player.Character
				local humanoid = if char then char:FindFirstChildOfClass("Humanoid") else nil
				local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
				if not humanoid or humanoid.Health <= 0 or not hrp then
					continue
				end

				local prevHeat = state.heat
				local prevSips = state.waterSips
				local prevShade = state.inShade

				-- Auto-deposit into Furnace when standing in Deposit Zone with Bucket/Sack/Roller
				local carryLvl = state.upgrades.MaxCarry or 1
				if state.carriedGrains > 0 and carryLvl >= 2 then
					local ddx = hrp.Position.X - computedDepositPos.X
					local ddz = hrp.Position.Z - computedDepositPos.Z
					if math.sqrt(ddx * ddx + ddz * ddz) <= DEPOSIT_ZONE_RADIUS then
						local totalSand = state.carriedGrains
						state.carriedGrains = 0
						if carryLvl >= 6 then
							local batches = math.min(5, totalSand)
							local perBatch = math.floor(totalSand / batches)
							local rem = totalSand % batches
							for b = 1, batches do
								local amt = perBatch + (if b <= rem then 1 else 0)
								if amt > 0 then
									table.insert(state.smeltQueue, { sand = amt, tierId = GlassConfig.GetTierForSand(amt).id })
								end
							end
							remotes.NotifyToast:FireClient(player, string.format("Auto-deposited %d sand from Roller (%d sacks)!", totalSand, batches))
						else
							table.insert(state.smeltQueue, { sand = totalSand, tierId = GlassConfig.GetTierForSand(totalSand).id })
							remotes.NotifyToast:FireClient(player, string.format("Auto-deposited %d sand into the Furnace!", totalSand))
						end
						updateCarryContainerVisual(player)
						pushPlayerStats(player)
					end
				end

				if state.hasUmbrella then
					state.heat = 0
					state.inShade = true
				else
					local inZone = false
					local pos = hrp.Position
					for _, zone in ipairs(shadeZones) do
						local dx = pos.X - zone.pos.X
						local dz = pos.Z - zone.pos.Z
						if math.sqrt(dx * dx + dz * dz) <= zone.radius then
							inZone = true
							break
						end
					end
					state.inShade = inZone

					if inZone then
						state.heat = math.max(0, state.heat - SaharaConfig.HEAT_COOL_PER_SEC * 0.25)
						state.waterSips = getUpgradeValue(state, "WaterCanteen")
					else
						local canteenLvl = state.upgrades.WaterCanteen or 1
						local totals = getRelicTotals(state)
						local resist = math.min(0.75, (canteenLvl - 1) * 0.1 + totals.heatResistPct)
						state.heat = math.min(100, state.heat + SaharaConfig.HEAT_GAIN_PER_SEC * 0.25 * (1 - resist))
						if state.heat >= 100 then
							state.heat = 0
							state.carriedGrains = 0
							humanoid.Health = 0
							remotes.NotifyToast:FireClient(player, "HEATSTROKE! You collapsed in the sun and dropped your sand!")
						end
					end
				end

				if math.abs(state.heat - prevHeat) >= 0.4 or state.waterSips ~= prevSips or state.inShade ~= prevShade then
					pushPlayerStats(player)
				end
			end
		end
	end)

	-- Furnace smelting loop: converts queued sand batches into sized glass panels on the 5-slot conveyor
	task.spawn(function()
		while true do
			task.wait(0.2)
			for player, state in pairs(playerStates) do
				if not state.inSahara then
					continue
				end
				if #state.conveyorPanels >= GlassConfig.MAX_CONVEYOR_PANELS then
					continue
				end

				if not state.activeSmelt and #state.smeltQueue > 0 then
					local job = table.remove(state.smeltQueue, 1) :: SmeltJob
					local tier = GlassConfig.GetTierById(job.tierId)
					local speedMult = getEffectiveSmeltMult(state)
					local duration = GlassConfig.GetBaseMeltTime(job.sand) / speedMult
					state.activeSmelt = {
						sand = job.sand,
						tierId = tier.id,
						elapsed = 0,
						duration = duration,
					}
					pushPlayerStats(player)
				elseif state.activeSmelt then
					local active = state.activeSmelt
					active.elapsed += 0.2
					if active.elapsed >= active.duration then
						local tier = GlassConfig.GetTierById(active.tierId)
						local rarity = GlassConfig.RollRarity(getUpgradeValue(state, "FurnaceTier"))
						local basePrice = getUpgradeValue(state, "GlassValue")
						local panelValue = math.max(1, math.round(active.sand * basePrice * tier.valueMult * rarity.valueMult))
						local panelId = state.nextPanelId
						state.nextPanelId += 1
						table.insert(state.conveyorPanels, {
							id = panelId,
							sand = active.sand,
							tierId = tier.id,
							rarityId = rarity.id,
							value = panelValue,
						})
						if rarity.id ~= "Common" and rarity.id ~= "Uncommon" then
							remotes.NotifyToast:FireClient(player, string.format("RARE GLASS! Forged %s %s worth %dc!", rarity.name, tier.name, panelValue))
						end
						state.activeSmelt = nil
						pushPlayerStats(player)
					else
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
