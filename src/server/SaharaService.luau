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
local VehicleConfig = require(Shared:WaitForChild("Config"):WaitForChild("VehicleConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

type TileData = {
	gx: number,
	gz: number,
	hp: number,
	maxHp: number,
	origHeight: number,
	height: number,
	pos: Vector3,
	protected: boolean,
	golden: boolean,
	sparklePart: Part?,
}

type RelicTotals = {
	carryPct: number,
	sellPct: number,
	smeltPct: number,
	scoopPct: number,
	walkSpeedPct: number,
	heatResistPct: number,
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
	equippedToolId: string,
	toolLevels: { [string]: number },
	ownedVehicles: { [string]: boolean },
	equippedVehicleId: string?,
	inVehicle: boolean,
	isVip: boolean,
	robuxLuckLevel: number,
	robuxGlassPriceLevel: number,
	upgrades: { [string]: number },
	relicTotals: RelicTotals,
	lastHudTickSig: string,
}

local SaharaService = {}

local remotes: Remotes.RemoteMap
local relicServiceRef: any = nil
local gridTiles: { [number]: { [number]: TileData? } } = {}
local dunesFolderRef: Folder? = nil
local playerStates: { [Player]: PlayerState } = {}
local totalWorldGrains = 0
local clearedWorldGrains = 0
local sectorTotals: { [number]: number } = {}
local sectorCleared: { [number]: number } = {}
local progressDirty = false
local computedSpawnPos = SaharaConfig.BASECAMP_SPAWN_POS
local computedShopPos = SaharaConfig.SHOP_STAND_POS
local computedDepositPos = SaharaConfig.SHOP_STAND_POS + Vector3.new(-16.5, 0, -6.5)
local computedGarageDepositPos = SaharaConfig.SHOP_STAND_POS + Vector3.new(-47, 0, -2)
local DEPOSIT_ZONE_RADIUS = 8.5
local DEPOSIT_ZONE_RADIUS_SQ = DEPOSIT_ZONE_RADIUS * DEPOSIT_ZONE_RADIUS
local GARAGE_DEPOSIT_RADIUS = 12
local GARAGE_DEPOSIT_RADIUS_SQ = GARAGE_DEPOSIT_RADIUS * GARAGE_DEPOSIT_RADIUS
local gridOriginX = 0
local gridOriginZ = 0
local worldMinX = 0
local worldMinZ = 0
local shadeZones: { { minX: number, maxX: number, minZ: number, maxZ: number } } = {}

local VOXEL_SIZE = 4
local Y_VOXELS = 9
local MAX_SLOPE_DIFF = 1.6
local physicsQueue: { { gx: number, gz: number } } = {}
local physicsHead = 1
local physicsTail = 0
local physicsQueued: { [number]: boolean } = {}
local lastSlideVfxTime = 0

type GlobalEventDef = {
	id: string,
	name: string,
	luckMult: number,
	sellMult: number,
	smeltMult: number,
	heatMult: number,
}
local GLOBAL_EVENTS: { GlobalEventDef } = {
	{ id = "luck_4x", name = "4x LUCK STORM!", luckMult = 4, sellMult = 1, smeltMult = 1, heatMult = 1 },
	{ id = "sell_2x", name = "2x GLASS MARKET BOOM!", luckMult = 1, sellMult = 2, smeltMult = 1, heatMult = 1 },
	{ id = "smelt_2x", name = "2x TURBO FURNACE!", luckMult = 1, sellMult = 1, smeltMult = 2, heatMult = 1 },
	{ id = "cool_breeze", name = "COOL DESERT BREEZE (50% Heat)!", luckMult = 1, sellMult = 1, smeltMult = 1, heatMult = 0.5 },
}
local activeGlobalEvent: GlobalEventDef? = nil
local activeEventEndsAt = 0

local function getSectorIndex(gx: number, gz: number): number
	local sx = math.clamp(math.floor(gx / (SaharaConfig.GRID_X / SaharaConfig.SECTORS_X)), 0, SaharaConfig.SECTORS_X - 1)
	local sz = math.clamp(math.floor(gz / (SaharaConfig.GRID_Z / SaharaConfig.SECTORS_Z)), 0, SaharaConfig.SECTORS_Z - 1)
	return sz * SaharaConfig.SECTORS_X + sx + 1
end

local function getPlayerSectorInfo(player: Player, posOverride: Vector3?): (string, number)
	local pos = posOverride
	if not pos then
		local char = player.Character
		local hrp = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if not hrp then
			return "Basecamp Plaza", 0
		end
		pos = hrp.Position
	end
	local gx = math.clamp(math.floor(((pos :: Vector3).X - worldMinX) / VOXEL_SIZE), 0, SaharaConfig.GRID_X - 1)
	local gz = math.clamp(math.floor(((pos :: Vector3).Z - worldMinZ) / VOXEL_SIZE), 0, SaharaConfig.GRID_Z - 1)
	local idx = getSectorIndex(gx, gz)
	local name = SaharaConfig.SECTOR_NAMES[idx] or ("Sector " .. tostring(idx))
	local tot = sectorTotals[idx] or 0
	local clr = sectorCleared[idx] or 0
	local pct = if tot > 0 then math.clamp((clr / tot) * 100, 0, 100) else 100
	return name, pct
end

local function enqueuePhysicsCell(gx: number, gz: number)
	if gx < 0 or gx >= SaharaConfig.GRID_X or gz < 0 or gz >= SaharaConfig.GRID_Z then
		return
	end
	local key = gx * 1024 + gz
	if physicsQueued[key] then
		return
	end
	physicsQueued[key] = true
	physicsTail += 1
	physicsQueue[physicsTail] = { gx = gx, gz = gz }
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
	return 1 + math.clamp(state.coinRelicSlots, 0, 3) + math.clamp(state.robuxRelicSlots, 0, 2) + (if state.isVip then 1 else 0)
end

local function computeRelicTotals(equippedRelics: { string }): RelicTotals
	local carryPct = 0
	local sellPct = 0
	local smeltPct = 0
	local scoopPct = 0
	local walkSpeedPct = 0
	local heatResistPct = 0
	for _, relicId in ipairs(equippedRelics) do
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

local function getRelicTotals(state: PlayerState): RelicTotals
	return state.relicTotals
end

local function getEffectiveMaxCarry(state: PlayerState): number
	local base = getUpgradeValue(state, "MaxCarry")
	if state.inVehicle and state.equippedVehicleId then
		local veh = VehicleConfig.GetById(state.equippedVehicleId)
		if veh then
			base = math.max(base, veh.carryCapacity)
		end
	end
	local totals = getRelicTotals(state)
	local vipMult = if state.isVip then 1.25 else 1
	return math.max(1, math.round(base * (1 + totals.carryPct) * vipMult))
end

local function getEffectiveScoopPower(state: PlayerState): number
	local toolLvl = math.max(1, state.toolLevels[state.equippedToolId] or 1)
	local base = UpgradeConfig.GetToolGrains(state.equippedToolId, toolLvl)
	if state.inVehicle and state.equippedVehicleId then
		local veh = VehicleConfig.GetById(state.equippedVehicleId)
		if veh then
			base = math.max(base, veh.scoopPower)
		end
	end
	local totals = getRelicTotals(state)
	local prestigeBonus = state.prestige * 0.20
	return math.max(1, math.round(base * (1 + prestigeBonus + totals.scoopPct)))
end

local function getEffectiveCooldown(state: PlayerState): number
	local toolLvl = math.max(1, state.toolLevels[state.equippedToolId] or 1)
	local toolCd = UpgradeConfig.GetToolCooldown(state.equippedToolId, toolLvl)
	if state.inVehicle and state.equippedVehicleId then
		local veh = VehicleConfig.GetById(state.equippedVehicleId)
		if veh then
			toolCd = veh.cooldown
		end
	end
	local cdMult = getUpgradeValue(state, "ScoopCooldown")
	return math.max(0.15, toolCd * cdMult)
end

local function getEffectiveSmeltMult(state: PlayerState): number
	local base = getUpgradeValue(state, "FurnaceSpeed")
	local totals = getRelicTotals(state)
	local prestigeBonus = state.prestige * 0.25
	local eventMult = if activeGlobalEvent then activeGlobalEvent.smeltMult else 1
	return math.max(0.1, base * getRobuxSmeltMult(state) * (1 + prestigeBonus) * (1 + totals.smeltPct) * eventMult)
end

function SaharaService.GetCoinMultiplier(player: Player): number
	local state = playerStates[player]
	if not state then
		return 1
	end
	local prestigeMult = 1 + state.prestige * SaharaConfig.PRESTIGE_BONUS_PER_LEVEL
	local friendMult = 1 + math.min(4, state.friendCount) * 0.15
	local vipMult = if state.isVip then 1.5 else 1
	local totals = getRelicTotals(state)
	return prestigeMult * friendMult * vipMult * (1 + totals.sellPct)
end

local function updatePrestigeBadge(player: Player)
	local state = playerStates[player]
	local char = player.Character
	local head = if char then char:FindFirstChild("Head") :: BasePart? else nil
	if not state or not head then
		return
	end
	local existing = head:FindFirstChild("PrestigeBadge")
	if state.prestige <= 0 and not state.isVip then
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
		if state.isVip and state.prestige > 0 then
			label.Text = string.format("[VIP] [P%d]", state.prestige)
		elseif state.isVip then
			label.Text = "[VIP]"
		else
			label.Text = string.format("[P%d]", state.prestige)
		end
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
	if not state.hasUmbrella or state.inVehicle then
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

local function updateWalkSpeed(player: Player)
	local state = playerStates[player]
	local char = player.Character
	local humanoid = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not state or not humanoid then
		return
	end
	local totals = getRelicTotals(state)
	local rawSpeed = getUpgradeValue(state, "WalkSpeed")
	if state.inVehicle and state.equippedVehicleId then
		local veh = VehicleConfig.GetById(state.equippedVehicleId)
		if veh then
			rawSpeed = math.max(rawSpeed, veh.speed)
		end
	end
	local baseSpeed = rawSpeed * (1 + totals.walkSpeedPct) * (if state.isVip then 1.25 else 1)
	local maxCarry = math.max(1, getEffectiveMaxCarry(state))
	local fillRatio = math.clamp(state.carriedGrains / maxCarry, 0, 1)
	local weightPenalty = fillRatio * 0.21
	humanoid.WalkSpeed = math.max(7, baseSpeed * (1 - weightPenalty))
end

local function updateVehicleVisual(player: Player)
	local state = playerStates[player]
	local char = player.Character
	if not state or not char then
		return
	end
	local existing = char:FindFirstChild("ActiveVehicleModel")
	if existing then
		existing:Destroy()
	end
	if not state.inVehicle or not state.equippedVehicleId then
		return
	end
	local veh = VehicleConfig.GetById(state.equippedVehicleId)
	if not veh then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return
	end

	local model = Instance.new("Model")
	model.Name = "ActiveVehicleModel"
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
		p.CFrame = hrp.CFrame * offset
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = hrp
		w.Part1 = p
		w.Parent = p
		return p
	end

	local isMega = (veh.id == "mega_twin_truck" or veh.id == "heavy_rig")
	local isMid = (veh.id == "suction_van" or veh.id == "sweeper_quad")
	local w = if isMega then 6.4 elseif isMid then 4.8 else 3.4
	local l = if isMega then 9.2 elseif isMid then 6.6 else 4.8
	local h = if isMega then 2.4 elseif isMid then 1.6 else 1.0

	-- Chassis + 4 wheels
	weldPart(Vector3.new(w, h, l), CFrame.new(0, -1.6, 0.3), veh.color, Enum.Material.Metal)
	for _, wOff in ipairs({
		Vector3.new(-w * 0.54, -2.4, -l * 0.34),
		Vector3.new(w * 0.54, -2.4, -l * 0.34),
		Vector3.new(-w * 0.54, -2.4, l * 0.34),
		Vector3.new(w * 0.54, -2.4, l * 0.34),
	}) do
		weldPart(Vector3.new(0.6, 1.3, 1.3), CFrame.new(wOff), Color3.fromRGB(30, 32, 36), Enum.Material.Plastic, Enum.PartType.Cylinder)
	end
	-- Rear Sand Tank
	weldPart(Vector3.new(w * 0.85, h * 1.15, l * 0.45), CFrame.new(0, -0.4 + h * 0.5, l * 0.25), Color3.fromRGB(228, 192, 118), Enum.Material.Sand)
	-- Rear Dust Emitter
	local dustAnchor = weldPart(Vector3.new(0.6, 0.4, 0.6), CFrame.new(0, -2.0, l * 0.52), Color3.fromRGB(234, 198, 124), Enum.Material.Sand)
	dustAnchor.Transparency = 1
	local tireDust = Instance.new("ParticleEmitter")
	tireDust.Color = ColorSequence.new(Color3.fromRGB(234, 198, 124))
	tireDust.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
	tireDust.Lifetime = NumberRange.new(0.35, 0.7)
	tireDust.Rate = 14
	tireDust.Speed = NumberRange.new(2, 5)
	tireDust.EmissionDirection = Enum.NormalId.Back
	tireDust.Parent = dustAnchor
	-- Front Suction Turbine(s)
	if veh.id == "mega_twin_truck" then
		-- Double sucking machines on front!
		weldPart(Vector3.new(1.5, 1.5, 2.2), CFrame.new(-1.8, -1.1, -l * 0.5 - 0.8), Color3.fromRGB(48, 52, 58), Enum.Material.Metal)
		weldPart(Vector3.new(1.5, 1.5, 2.2), CFrame.new(1.8, -1.1, -l * 0.5 - 0.8), Color3.fromRGB(48, 52, 58), Enum.Material.Metal)
		weldPart(Vector3.new(1.7, 1.7, 0.4), CFrame.new(-1.8, -1.1, -l * 0.5 - 2.0), veh.accentColor, Enum.Material.Neon)
		weldPart(Vector3.new(1.7, 1.7, 0.4), CFrame.new(1.8, -1.1, -l * 0.5 - 2.0), veh.accentColor, Enum.Material.Neon)
	else
		weldPart(Vector3.new(1.4, 1.2, 1.6), CFrame.new(0, -1.1, -l * 0.5 - 0.6), Color3.fromRGB(48, 52, 58), Enum.Material.Metal)
		weldPart(Vector3.new(1.6, 1.4, 0.35), CFrame.new(0, -1.1, -l * 0.5 - 1.5), veh.accentColor, Enum.Material.Neon)
	end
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
	updateWalkSpeed(player)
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

	local toolId = state.equippedToolId
	if toolId == "bare_hands" or state.inVehicle then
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

	if toolId == "teaspoon" then
		addWeldedPart(Vector3.new(0.1, 0.1, 0.75), CFrame.new(0, -0.2, -0.35), Color3.fromRGB(205, 212, 222), Enum.Material.Metal)
		addWeldedPart(Vector3.new(0.26, 0.08, 0.32), CFrame.new(0, -0.2, -0.82), Color3.fromRGB(220, 226, 236), Enum.Material.Metal)
	elseif toolId == "tablespoon" then
		addWeldedPart(Vector3.new(0.13, 0.13, 1.05), CFrame.new(0, -0.2, -0.45), Color3.fromRGB(190, 198, 210), Enum.Material.Metal)
		addWeldedPart(Vector3.new(0.42, 0.1, 0.52), CFrame.new(0, -0.2, -1.1), Color3.fromRGB(215, 222, 232), Enum.Material.Metal)
	elseif toolId == "sandbox_shovel" then
		addWeldedPart(Vector3.new(0.18, 0.18, 1.4), CFrame.new(0, -0.2, -0.55), Color3.fromRGB(235, 92, 72), Enum.Material.Plastic)
		addWeldedPart(Vector3.new(0.55, 0.12, 0.65), CFrame.new(0, -0.2, -1.35), Color3.fromRGB(245, 204, 68), Enum.Material.Plastic)
	elseif toolId == "metal_scoop" then
		addWeldedPart(Vector3.new(0.18, 0.18, 1.5), CFrame.new(0, -0.2, -0.6), Color3.fromRGB(190, 196, 204), Enum.Material.Metal)
		addWeldedPart(Vector3.new(0.65, 0.14, 0.75), CFrame.new(0, -0.2, -1.45), Color3.fromRGB(210, 216, 224), Enum.Material.Metal)
	elseif toolId == "garden_trowel" then
		addWeldedPart(Vector3.new(0.22, 0.22, 0.9), CFrame.new(0, -0.2, -0.4), Color3.fromRGB(132, 86, 48), Enum.Material.Wood)
		addWeldedPart(Vector3.new(0.75, 0.12, 1.0), CFrame.new(0, -0.2, -1.2), Color3.fromRGB(175, 182, 190), Enum.Material.Metal)
	elseif toolId == "desert_shovel" then
		addWeldedPart(Vector3.new(0.22, 0.22, 2.8), CFrame.new(0, -0.2, -1.1), Color3.fromRGB(142, 92, 52), Enum.Material.Wood)
		addWeldedPart(Vector3.new(1.1, 0.14, 1.2), CFrame.new(0, -0.2, -2.7), Color3.fromRGB(224, 178, 72), Enum.Material.Metal)
	elseif toolId == "sand_pusher" then
		addWeldedPart(Vector3.new(0.24, 0.24, 3.0), CFrame.new(0, -0.2, -1.2), Color3.fromRGB(64, 68, 76), Enum.Material.Metal)
		addWeldedPart(Vector3.new(2.2, 0.45, 0.35), CFrame.new(0, -0.2, -2.85), Color3.fromRGB(245, 168, 56), Enum.Material.Metal)
	elseif toolId == "mini_vac" then
		addWeldedPart(Vector3.new(0.55, 0.55, 1.5), CFrame.new(0, -0.15, -0.8), Color3.fromRGB(58, 152, 235), Enum.Material.Plastic)
		addWeldedPart(Vector3.new(0.32, 0.32, 1.2), CFrame.new(0, -0.15, -1.9), Color3.fromRGB(82, 86, 94), Enum.Material.Metal)
		addWeldedPart(Vector3.new(0.65, 0.65, 0.25), CFrame.new(0, -0.15, -2.55), Color3.fromRGB(92, 232, 255), Enum.Material.Neon)
	else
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

	local lvl = state.upgrades.MaxCarry or 1
	local existing = char:FindFirstChild("CarryContainerModel")
	if lvl <= 1 or state.inVehicle then
		if existing then
			existing:Destroy()
		end
		return
	end

	local fillRatio = math.clamp(state.carriedGrains / math.max(1, getEffectiveMaxCarry(state)), 0, 1)

	-- Fast path: avoid destroying/recreating container geometry on every single scoop
	if existing and existing:GetAttribute("ContainerLvl") == lvl then
		if lvl >= 4 and lvl <= 5 then
			-- Sand Sacks don't change appearance with fillRatio
			return
		elseif lvl >= 6 then
			-- Toggle pre-built cart sack visibility instead of rebuilding 22 instances
			local visibleSacks = math.ceil(fillRatio * 5)
			for sIdx = 1, 5 do
				local sack = existing:FindFirstChild("CartSack_" .. tostring(sIdx)) :: BasePart?
				if sack then
					sack.Transparency = if sIdx <= visibleSacks then 0 else 1
				end
			end
			return
		end
	end

	if existing then
		existing:Destroy()
	end
	local torso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	if not torso then
		return
	end

	local model = Instance.new("Model")
	model.Name = "CarryContainerModel"
	model:SetAttribute("ContainerLvl", lvl)
	model.Parent = char

	local function weldPart(size: Vector3, offset: CFrame, color: Color3, mat: Enum.Material, shape: Enum.PartType?, name: string?): Part
		local p = Instance.new("Part")
		if name then
			p.Name = name
		end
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
		-- 5-Sack Roller Cart trailing behind player (pre-build all 5 sacks and toggle transparency)
		local cartColor = if lvl == 6 then Color3.fromRGB(72, 78, 88) elseif lvl == 7 then Color3.fromRGB(58, 138, 224) else Color3.fromRGB(235, 178, 52)
		weldPart(Vector3.new(3.6, 0.25, 4.4), CFrame.new(0, -1.7, 3.6), cartColor, Enum.Material.Metal)
		weldPart(Vector3.new(0.25, 0.25, 2.8), CFrame.new(0, -1.2, 1.6), Color3.fromRGB(92, 96, 104), Enum.Material.Metal)
		for _, wOff in ipairs({ Vector3.new(-1.8, -2.0, 2.2), Vector3.new(1.8, -2.0, 2.2), Vector3.new(-1.8, -2.0, 5.0), Vector3.new(1.8, -2.0, 5.0) }) do
			weldPart(Vector3.new(0.4, 0.8, 0.8), CFrame.new(wOff), Color3.fromRGB(32, 32, 36), Enum.Material.Plastic, Enum.PartType.Cylinder)
		end
		local visibleSacks = math.ceil(fillRatio * 5)
		for sIdx = 1, 5 do
			local zOff = 2.0 + (sIdx - 1) * 0.78
			local sack = weldPart(Vector3.new(2.6, 0.75, 0.65), CFrame.new(0, -1.2, zOff), Color3.fromRGB(196, 162, 108), Enum.Material.Fabric, nil, "CartSack_" .. tostring(sIdx))
			sack.Transparency = if sIdx <= visibleSacks then 0 else 1
		end
	end
end

local function updateCarriedGlassVisual(player: Player)
	local state = playerStates[player]
	local char = player.Character
	if not state or not char then
		return
	end
	local existing = char:FindFirstChild("CarriedGlassStackModel")
	if existing then
		existing:Destroy()
	end
	local count = #state.carriedPanels
	if count == 0 then
		return
	end
	local torso = (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")) :: BasePart?
	if not torso then
		return
	end

	local model = Instance.new("Model")
	model.Name = "CarriedGlassStackModel"
	model.Parent = char

	local maxVisible = math.min(count, 8)
	for i = 1, maxVisible do
		local panel = state.carriedPanels[i]
		local rarity = GlassConfig.GetRarityById(panel.rarityId or "Common")
		local p = Instance.new("Part")
		p.Name = "CarriedGlass_" .. tostring(i)
		p.Size = Vector3.new(1.9, 0.22, 1.4)
		p.Color = rarity.color
		p.Material = Enum.Material.Glass
		p.Transparency = 0.22
		p.CanCollide = false
		p.CanQuery = false
		p.Massless = true
		p.CFrame = torso.CFrame * CFrame.new(0, 1.4 + (i - 1) * 0.26, -1.25)
		p.Parent = model
		local w = Instance.new("WeldConstraint")
		w.Part0 = torso
		w.Part1 = p
		w.Parent = p
	end
end

local function pushHudTick(player: Player, posOverride: Vector3?)
	local state = playerStates[player]
	if not state or not state.inSahara then
		return
	end
	local activeInfo: { tierId: string, remaining: number, duration: number }? = nil
	local remRounded = -1
	if state.activeSmelt then
		local rem = math.max(0, state.activeSmelt.duration - state.activeSmelt.elapsed)
		remRounded = math.floor(rem * 10)
		activeInfo = {
			tierId = state.activeSmelt.tierId,
			remaining = rem,
			duration = state.activeSmelt.duration,
		}
	end
	local sectorName, sectorPct = getPlayerSectorInfo(player, posOverride)
	local sig = string.format(
		"%d:%d:%d:%s:%d:%d",
		math.floor(state.heat * 10),
		if state.inShade then 1 else 0,
		state.waterSips,
		sectorName,
		math.floor(sectorPct * 10),
		remRounded
	)
	if state.lastHudTickSig == sig then
		return
	end
	state.lastHudTickSig = sig
	remotes.HudTickUpdated:FireClient(player, {
		heat = state.heat,
		inShade = state.inShade,
		waterSips = state.waterSips,
		activeSmelt = activeInfo,
		sectorName = sectorName,
		sectorPercent = sectorPct,
	})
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
		effectiveCooldown = getEffectiveCooldown(state),
		glassSellBonus = getUpgradeValue(state, "GlassSellBonus"),
		equippedToolId = state.equippedToolId,
		toolLevels = state.toolLevels,
		ownedVehicles = state.ownedVehicles,
		equippedVehicleId = state.equippedVehicleId,
		inVehicle = state.inVehicle,
		isVip = state.isVip,
		robuxLuckLevel = state.robuxLuckLevel,
		robuxGlassPriceLevel = state.robuxGlassPriceLevel,
		toolName = UpgradeConfig.GetToolById(state.equippedToolId).name,
		toolArchetype = if state.inVehicle then "vacuum" else UpgradeConfig.GetToolById(state.equippedToolId).archetype,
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
	local nx = gx * 0.036
	local nz = gz * 0.036
	local n1 = math.noise(nx, nz, 1.7) -- roughly -0.5 .. 0.5
	local n2 = math.noise(nx * 2.0, nz * 2.0, 4.3) * 0.3
	local ridge = math.sin(gx * 0.065 + gz * 0.045) * 0.22
	local normalized = math.clamp((n1 + n2 + ridge + 0.55) / 1.1, 0, 1)
	return SaharaConfig.MIN_DUNE_HEIGHT
		+ normalized * (SaharaConfig.MAX_DUNE_HEIGHT - SaharaConfig.MIN_DUNE_HEIGHT)
end

local function syncTerrainRegion(minGx: number, maxGx: number, minGz: number, maxGz: number)
	local cMinGx = math.clamp(minGx, 0, SaharaConfig.GRID_X - 1)
	local cMaxGx = math.clamp(maxGx, 0, SaharaConfig.GRID_X - 1)
	local cMinGz = math.clamp(minGz, 0, SaharaConfig.GRID_Z - 1)
	local cMaxGz = math.clamp(maxGz, 0, SaharaConfig.GRID_Z - 1)
	if cMinGx > cMaxGx or cMinGz > cMaxGz then
		return
	end

	local sizeX = cMaxGx - cMinGx + 1
	local sizeZ = cMaxGz - cMinGz + 1

	local materials = table.create(sizeX)
	local occupancies = table.create(sizeX)
	for ix = 1, sizeX do
		local gx = cMinGx + ix - 1
		local col = gridTiles[gx]
		local matY = table.create(Y_VOXELS)
		local occY = table.create(Y_VOXELS)
		for vy = 1, Y_VOXELS do
			matY[vy] = table.create(sizeZ)
			occY[vy] = table.create(sizeZ)
		end
		for iz = 1, sizeZ do
			local gz = cMinGz + iz - 1
			local tile = if col then col[gz] else nil
			local h = if tile and tile.hp > 0 then tile.height else 0
			local mat = if tile and tile.protected then Enum.Material.Sandstone else Enum.Material.Sand
			for vy = 1, Y_VOXELS do
				local yBot = (vy - 1) * VOXEL_SIZE
				local occ = math.clamp((h - yBot) / VOXEL_SIZE, 0, 1)
				if occ > 0.01 then
					matY[vy][iz] = mat
					occY[vy][iz] = occ
				else
					matY[vy][iz] = Enum.Material.Air
					occY[vy][iz] = 0
				end
			end
		end
		materials[ix] = matY
		occupancies[ix] = occY
	end

	local rMin = Vector3.new(worldMinX + cMinGx * VOXEL_SIZE, 0, worldMinZ + cMinGz * VOXEL_SIZE)
	local rMax = Vector3.new(worldMinX + (cMaxGx + 1) * VOXEL_SIZE, Y_VOXELS * VOXEL_SIZE, worldMinZ + (cMaxGz + 1) * VOXEL_SIZE)
	Workspace.Terrain:WriteVoxels(Region3.new(rMin, rMax), VOXEL_SIZE, materials, occupancies)
end

local function buildStallFrame(parent: Folder, name: string, pos: Vector3, stripeA: Color3, stripeB: Color3, signText: string, signColor: Color3): Part
	local stall = Instance.new("Folder")
	stall.Name = name
	stall.Parent = parent

	local counter = makePart({
		name = "Counter",
		size = Vector3.new(13.0, 4.4, 6.2),
		position = pos + Vector3.new(0, 2.2, 0),
		color = Color3.fromRGB(132, 86, 48),
		material = Enum.Material.WoodPlanks,
		parent = stall,
	})
	makePart({
		name = "CounterTop",
		size = Vector3.new(13.8, 0.55, 7.0),
		position = pos + Vector3.new(0, 4.65, 0),
		color = Color3.fromRGB(178, 128, 76),
		material = Enum.Material.Wood,
		parent = stall,
	})
	for i, offset in ipairs({
		Vector3.new(-6.0, 7.3, -2.6),
		Vector3.new(6.0, 7.3, -2.6),
		Vector3.new(-6.0, 7.3, 2.6),
		Vector3.new(6.0, 7.3, 2.6),
	}) do
		makePart({
			name = "Post_" .. tostring(i),
			size = Vector3.new(0.75, 10.2, 0.75),
			position = pos + offset,
			color = Color3.fromRGB(110, 72, 40),
			material = Enum.Material.Wood,
			parent = stall,
		})
	end
	for i, col in ipairs({ stripeA, stripeB, stripeA, stripeB }) do
		local xOff = -5.1 + (i - 1) * 3.4
		makePart({
			name = "Canopy_" .. tostring(i),
			size = Vector3.new(3.4, 0.6, 8.2),
			position = pos + Vector3.new(xOff, 12.6, 0),
			color = col,
			material = Enum.Material.Fabric,
			parent = stall,
		})
	end
	local signPart = makePart({
		name = "StallSign",
		size = Vector3.new(12.2, 2.2, 0.4),
		position = pos + Vector3.new(0, 10.6, -2.9),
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
	light.Range = 30
	light.Parent = counter
	return counter
end

local function buildShopStand(basecampFolder: Folder, standPos: Vector3)
	local standFolder = Instance.new("Folder")
	standFolder.Name = "ShopStand"
	standFolder.Parent = basecampFolder

	-- STALL 1: Glass Market Stall (Separate Selling Stall)
	local marketPos = standPos + Vector3.new(1.5, 0, 0)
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
	makePart({ name = "DisplayPaneA", size = Vector3.new(1.9, 1.6, 0.25), position = marketPos + Vector3.new(3.2, 5.7, 0.7), color = Color3.fromRGB(92, 235, 148), material = Enum.Material.Glass, parent = standFolder })
	makePart({ name = "DisplayPaneB", size = Vector3.new(1.9, 2.1, 0.25), position = marketPos + Vector3.new(4.8, 5.95, -0.4), color = Color3.fromRGB(186, 108, 255), material = Enum.Material.Glass, parent = standFolder })

	local sellTray = makePart({
		name = "SellTray",
		size = Vector3.new(4.2, 0.4, 2.6),
		position = marketPos + Vector3.new(-1.8, 5.1, 0),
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
	sellPrompt.MaxActivationDistance = 14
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
			local sellBonus = getUpgradeValue(state, "GlassSellBonus")
			local robuxPriceMult = 1 + 0.35 * state.robuxGlassPriceLevel
			local eventSellMult = if activeGlobalEvent then activeGlobalEvent.sellMult else 1
			state.coins += math.max(1, math.round(totalValue * mult * sellBonus * robuxPriceMult * eventSellMult))
			table.clear(state.carriedPanels)
			updateCarriedGlassVisual(player)
			pushPlayerStats(player)
		end
	end)

	-- STALL 2: Tool & Upgrade Shop Stall (Separate Upgrade Stall)
	local upgradeStallPos = standPos + Vector3.new(18.5, 0, 0)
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
	makePart({ name = "PropHandle", size = Vector3.new(0.3, 0.3, 3.0), position = upgradeStallPos + Vector3.new(-3.6, 5.3, 0), color = Color3.fromRGB(132, 86, 48), material = Enum.Material.Wood, parent = standFolder })
	makePart({ name = "PropBlade", size = Vector3.new(1.2, 0.22, 1.35), position = upgradeStallPos + Vector3.new(-3.6, 5.3, -1.8), color = Color3.fromRGB(245, 198, 72), material = Enum.Material.Metal, parent = standFolder })

	local upgradePad = makePart({
		name = "UpgradeCounterPad",
		size = Vector3.new(4.2, 0.4, 2.6),
		position = upgradeStallPos + Vector3.new(1.8, 5.1, 0),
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
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = upgradePad

	prompt.Triggered:Connect(function(player: Player)
		local state = playerStates[player]
		if state and state.inSahara then
			remotes.OpenShop:FireClient(player)
		end
	end)

	-- Conveyor Belt connecting Sahara Furnace (-25) to Glass Market Stall (+1.5)
	local conveyorFolder = Instance.new("Folder")
	conveyorFolder.Name = "ConveyorBelt"
	conveyorFolder.Parent = standFolder

	local beltFrame = makePart({
		name = "BeltFrame",
		size = Vector3.new(16.5, 1.5, 4.6),
		position = standPos + Vector3.new(-13.5, 0.75, 0),
		color = Color3.fromRGB(54, 58, 64),
		material = Enum.Material.Metal,
		parent = conveyorFolder,
	})
	makePart({
		name = "BeltSurface",
		size = Vector3.new(16.0, 0.22, 3.5),
		position = standPos + Vector3.new(-13.5, 1.58, 0),
		color = Color3.fromRGB(36, 38, 42),
		material = Enum.Material.DiamondPlate,
		parent = conveyorFolder,
	})
	makePart({ name = "RailNorth", size = Vector3.new(16.5, 0.6, 0.35), position = standPos + Vector3.new(-13.5, 1.8, -2.1), color = Color3.fromRGB(235, 178, 56), material = Enum.Material.Metal, parent = conveyorFolder })
	makePart({ name = "RailSouth", size = Vector3.new(16.5, 0.6, 0.35), position = standPos + Vector3.new(-13.5, 1.8, 2.1), color = Color3.fromRGB(235, 178, 56), material = Enum.Material.Metal, parent = conveyorFolder })

	for slotIdx = 1, GlassConfig.MAX_CONVEYOR_PANELS do
		local slotX = -19.5 + (slotIdx - 1) * 3.0
		makePart({
			name = "ConveyorSlot_" .. tostring(slotIdx),
			size = Vector3.new(2.5, 0.12, 2.8),
			position = standPos + Vector3.new(slotX, 1.72, 0),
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
	collectPrompt.MaxActivationDistance = 15
	collectPrompt.RequiresLineOfSight = false
	collectPrompt.Parent = beltFrame

	collectPrompt.Triggered:Connect(function(player: Player)
		local state = playerStates[player]
		if state and state.inSahara and #state.conveyorPanels > 0 then
			for _, panel in ipairs(state.conveyorPanels) do
				table.insert(state.carriedPanels, panel)
			end
			table.clear(state.conveyorPanels)
			updateCarriedGlassVisual(player)
			pushPlayerStats(player)
		end
	end)

	-- Upgraded Sahara Furnace at (-25, 0, 0)
	local furnacePos = standPos + Vector3.new(-25, 0, 0)
	local furnaceFolder = Instance.new("Folder")
	furnaceFolder.Name = "SaharaFurnace"
	furnaceFolder.Parent = standFolder

	local kilnBase = makePart({
		name = "KilnBase",
		size = Vector3.new(9.6, 7.6, 9.6),
		position = furnacePos + Vector3.new(0, 3.8, 0),
		color = Color3.fromRGB(64, 56, 52),
		material = Enum.Material.Slate,
		parent = furnaceFolder,
	})
	makePart({
		name = "IronBandLower",
		size = Vector3.new(10.1, 0.65, 10.1),
		position = furnacePos + Vector3.new(0, 1.6, 0),
		color = Color3.fromRGB(42, 44, 48),
		material = Enum.Material.Metal,
		parent = furnaceFolder,
	})
	makePart({
		name = "IronBandUpper",
		size = Vector3.new(10.1, 0.65, 10.1),
		position = furnacePos + Vector3.new(0, 6.6, 0),
		color = Color3.fromRGB(42, 44, 48),
		material = Enum.Material.Metal,
		parent = furnaceFolder,
	})
	makePart({
		name = "KilnCap",
		size = Vector3.new(7.4, 2.2, 7.4),
		position = furnacePos + Vector3.new(0, 8.7, 0),
		color = Color3.fromRGB(76, 66, 60),
		material = Enum.Material.Slate,
		parent = furnaceFolder,
	})
	makePart({
		name = "KilnChimney",
		size = Vector3.new(3.8, 7.2, 3.8),
		position = furnacePos + Vector3.new(0, 13.4, 0),
		color = Color3.fromRGB(48, 44, 42),
		material = Enum.Material.Metal,
		parent = furnaceFolder,
	})
	local fireChamber = makePart({
		name = "FireChamber",
		size = Vector3.new(4.8, 3.8, 0.7),
		position = furnacePos + Vector3.new(0, 2.8, -4.7),
		color = Color3.fromRGB(255, 118, 36),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = furnaceFolder,
	})
	local furnaceLight = Instance.new("PointLight")
	furnaceLight.Color = Color3.fromRGB(255, 138, 48)
	furnaceLight.Brightness = 3.2
	furnaceLight.Range = 32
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
	furnaceBillboard.Size = UDim2.fromOffset(300, 64)
	furnaceBillboard.StudsOffset = Vector3.new(0, 13.5, 0)
	furnaceBillboard.MaxDistance = 90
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
	furnacePrompt.MaxActivationDistance = 15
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
			updateWalkSpeed(player)
			pushPlayerStats(player)
		end
	end)

	-- Clearly Marked Auto-Deposit Zone in front of Sahara Furnace
	computedDepositPos = furnacePos + Vector3.new(0, 0, -10.8)
	local depPad = makePart({
		name = "DepositZonePad",
		size = Vector3.new(11, 0.3, 11),
		position = computedDepositPos + Vector3.new(0, 0.16, 0),
		color = Color3.fromRGB(255, 188, 56),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = furnaceFolder,
	})
	for _, bOff in ipairs({ Vector3.new(-5.2, 1.6, -5.2), Vector3.new(5.2, 1.6, -5.2), Vector3.new(-5.2, 1.6, 5.2), Vector3.new(5.2, 1.6, 5.2) }) do
		makePart({
			name = "DepositBollard",
			size = Vector3.new(0.6, 3.2, 0.6),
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
		size = Vector3.new(11.5, 2.4, 0.4),
		position = computedDepositPos + Vector3.new(0, 7.2, -5.2),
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

	-- Sole Shade Spot on the Map: Basecamp Shade Pavilion covering Furnace & Shop Stalls
	local pavFolder = Instance.new("Folder")
	pavFolder.Name = "BasecampShadePavilion"
	pavFolder.Parent = standFolder

	local pavCenter = standPos + Vector3.new(-2, 0, -4.5)
	for idx, pOff in ipairs({
		Vector3.new(-30.4, 7.6, -13.4),
		Vector3.new(0, 7.6, -13.4),
		Vector3.new(30.4, 7.6, -13.4),
		Vector3.new(-30.4, 7.6, 13.4),
		Vector3.new(0, 7.6, 13.4),
		Vector3.new(30.4, 7.6, 13.4),
	}) do
		makePart({
			name = "PavilionPost_" .. tostring(idx),
			size = Vector3.new(1.2, 15.2, 1.2),
			position = pavCenter + pOff,
			color = Color3.fromRGB(115, 76, 44),
			material = Enum.Material.Wood,
			parent = pavFolder,
		})
	end
	makePart({ name = "FrontBeam", size = Vector3.new(62, 0.9, 0.9), position = pavCenter + Vector3.new(0, 15.1, -13.4), color = Color3.fromRGB(92, 60, 34), material = Enum.Material.Wood, parent = pavFolder })
	makePart({ name = "BackBeam", size = Vector3.new(62, 0.9, 0.9), position = pavCenter + Vector3.new(0, 15.1, 13.4), color = Color3.fromRGB(92, 60, 34), material = Enum.Material.Wood, parent = pavFolder })
	makePart({ name = "LeftBeam", size = Vector3.new(0.9, 0.9, 28), position = pavCenter + Vector3.new(-30.4, 15.1, 0), color = Color3.fromRGB(92, 60, 34), material = Enum.Material.Wood, parent = pavFolder })
	makePart({ name = "RightBeam", size = Vector3.new(0.9, 0.9, 28), position = pavCenter + Vector3.new(30.4, 15.1, 0), color = Color3.fromRGB(92, 60, 34), material = Enum.Material.Wood, parent = pavFolder })

	for i = 1, 8 do
		local xOff = -27.125 + (i - 1) * 7.75
		local col = if i % 2 == 1 then Color3.fromRGB(242, 224, 188) else Color3.fromRGB(198, 108, 68)
		makePart({
			name = "ShadeRoof_" .. tostring(i),
			size = Vector3.new(7.75, 0.45, 28),
			position = pavCenter + Vector3.new(xOff, 15.6, 0),
			color = col,
			material = Enum.Material.Fabric,
			parent = pavFolder,
		})
	end

	local pavSign = makePart({
		name = "PavilionSign",
		size = Vector3.new(18, 2.0, 0.4),
		position = pavCenter + Vector3.new(0, 14.0, -13.9),
		color = Color3.fromRGB(36, 28, 20),
		material = Enum.Material.Wood,
		parent = pavFolder,
	})
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gui = Instance.new("SurfaceGui")
		gui.Face = face
		gui.Parent = pavSign
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(1, 1)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBlack
		lbl.Text = "BASECAMP SHADE — COOL & REFILL WATER"
		lbl.TextColor3 = Color3.fromRGB(128, 245, 255)
		lbl.TextScaled = true
		lbl.Parent = gui
	end

	-- Basecamp Sand Vacuum Garage & Furnace Suction Pipe
	local garagePos = furnacePos + Vector3.new(-22, 0, -2)
	local garageFolder = Instance.new("Folder")
	garageFolder.Name = "SandGarage"
	garageFolder.Parent = standFolder

	makePart({ name = "GarageBack", size = Vector3.new(20, 11, 1.2), position = garagePos + Vector3.new(0, 5.5, 7.5), color = Color3.fromRGB(66, 72, 80), material = Enum.Material.Metal, parent = garageFolder })
	makePart({ name = "GarageWallL", size = Vector3.new(1.2, 11, 16), position = garagePos + Vector3.new(-9.4, 5.5, 0), color = Color3.fromRGB(66, 72, 80), material = Enum.Material.Metal, parent = garageFolder })
	makePart({ name = "GarageWallR", size = Vector3.new(1.2, 11, 16), position = garagePos + Vector3.new(9.4, 5.5, 0), color = Color3.fromRGB(66, 72, 80), material = Enum.Material.Metal, parent = garageFolder })
	makePart({ name = "GarageRoof", size = Vector3.new(21, 1, 17), position = garagePos + Vector3.new(0, 11.4, 0), color = Color3.fromRGB(214, 152, 58), material = Enum.Material.Metal, parent = garageFolder })

	-- Overhead suction pipe connecting Garage into SaharaFurnace
	makePart({ name = "FurnaceSuctionPipe", size = Vector3.new(14, 1.6, 1.6), position = garagePos + Vector3.new(15.5, 8.2, 2), color = Color3.fromRGB(108, 114, 124), material = Enum.Material.Metal, parent = garageFolder })

	local garageSign = makePart({ name = "GarageSign", size = Vector3.new(16, 2.2, 0.4), position = garagePos + Vector3.new(0, 9.6, -7.8), color = Color3.fromRGB(26, 28, 32), material = Enum.Material.Metal, parent = garageFolder })
	for _, face in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local gGui = Instance.new("SurfaceGui")
		gGui.Face = face
		gGui.Parent = garageSign
		local gLbl = Instance.new("TextLabel")
		gLbl.Size = UDim2.fromScale(1, 1)
		gLbl.BackgroundTransparency = 1
		gLbl.Font = Enum.Font.GothamBlack
		gLbl.Text = "SAND VACUUM GARAGE — [E] VEHICLES"
		gLbl.TextColor3 = Color3.fromRGB(115, 240, 255)
		gLbl.TextScaled = true
		gLbl.Parent = gGui
	end

	computedGarageDepositPos = garagePos + Vector3.new(0, 0, -2)
	makePart({
		name = "GarageDepositPad",
		size = Vector3.new(14, 0.28, 12),
		position = computedGarageDepositPos + Vector3.new(0, 0.15, 0),
		color = Color3.fromRGB(92, 224, 255),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = garageFolder,
	})
	local gTerm = makePart({
		name = "GarageTerminal",
		size = Vector3.new(2.4, 3.8, 2.0),
		position = garagePos + Vector3.new(7.2, 1.9, -6.2),
		color = Color3.fromRGB(58, 168, 235),
		material = Enum.Material.Metal,
		parent = garageFolder,
	})
	local garagePrompt = Instance.new("ProximityPrompt")
	garagePrompt.Name = "OpenGaragePrompt"
	garagePrompt.KeyboardKeyCode = Enum.KeyCode.E
	garagePrompt.ActionText = "Open Vehicle Garage"
	garagePrompt.ObjectText = "Sand Vacuum Garage"
	garagePrompt.HoldDuration = 0
	garagePrompt.MaxActivationDistance = 15
	garagePrompt.RequiresLineOfSight = false
	garagePrompt.Parent = gTerm
	garagePrompt.Triggered:Connect(function(player: Player)
		local state = playerStates[player]
		if state and state.inSahara then
			remotes.OpenGarage:FireClient(player)
		end
	end)
end

local function createSandTile(gx: number, gz: number, wx: number, wz: number, height: number, isProtected: boolean, hpOverride: number?): TileData
	local dunesFolder = dunesFolderRef :: Folder
	local hp = hpOverride or math.max(1, math.round(height * SaharaConfig.GRAINS_PER_STUD))
	local isGolden = (not isProtected) and (math.random() < 0.015)

	local pos = Vector3.new(wx, height * 0.5, wz)

	local sparklePart: Part? = nil
	if isGolden then
		local sp = makePart({
			name = "GoldenVein_" .. tostring(gx) .. "_" .. tostring(gz),
			size = Vector3.new(1, 1, 1),
			position = Vector3.new(wx, height + 0.3, wz),
			color = Color3.fromRGB(255, 212, 68),
			material = Enum.Material.Neon,
			canCollide = false,
			parent = dunesFolder,
		})
		sp.Transparency = 1
		sp.CanQuery = false
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 236, 120))
		sparkle.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.38),
			NumberSequenceKeypoint.new(1, 0),
		})
		sparkle.Lifetime = NumberRange.new(0.6, 1.2)
		sparkle.Rate = 6
		sparkle.Speed = NumberRange.new(1, 3)
		sparkle.EmissionDirection = Enum.NormalId.Top
		sparkle.Parent = sp
		sparklePart = sp
	end

	local tileData: TileData = {
		gx = gx,
		gz = gz,
		hp = hp,
		maxHp = hp,
		origHeight = height,
		height = height,
		pos = pos,
		protected = isProtected,
		golden = isGolden,
		sparklePart = sparklePart,
	}
	gridTiles[gx][gz] = tileData
	return tileData
end

local function buildBuriedLandmarks(mapFolder: Folder)
	local lmFolder = Instance.new("Folder")
	lmFolder.Name = "BuriedLandmarks"
	lmFolder.Parent = mapFolder

	local center = SaharaConfig.CENTER_POS

	-- 1) Sunken Stepped Pyramid (North-West sector)
	local pyrPos = center + Vector3.new(-110, 0, -90)
	for step = 0, 5 do
		local w = 28 - step * 4.2
		makePart({
			name = "PyramidStep_" .. tostring(step),
			size = Vector3.new(w, 2.2, w),
			position = pyrPos + Vector3.new(0, 1.1 + step * 2.2, 0),
			color = if step == 5 then Color3.fromRGB(255, 214, 74) else Color3.fromRGB(202, 166, 108),
			material = if step == 5 then Enum.Material.Neon else Enum.Material.Sandstone,
			parent = lmFolder,
		})
	end

	-- 2) Crashed Desert UFO (North-East sector)
	local ufoPos = center + Vector3.new(105, 3.5, -80)
	local hull = makePart({
		name = "UFOHull",
		size = Vector3.new(22, 3.2, 22),
		position = ufoPos,
		color = Color3.fromRGB(142, 152, 164),
		material = Enum.Material.Metal,
		parent = lmFolder,
	})
	hull.Shape = Enum.PartType.Cylinder
	hull.CFrame = CFrame.new(ufoPos) * CFrame.Angles(0, 0, math.rad(90))
	local dome = makePart({
		name = "UFODome",
		size = Vector3.new(10, 6, 10),
		position = ufoPos + Vector3.new(0, 2.8, 0),
		color = Color3.fromRGB(92, 238, 255),
		material = Enum.Material.Glass,
		parent = lmFolder,
	})
	dome.Shape = Enum.PartType.Ball
	dome.Transparency = 0.25
	local ufoRing = makePart({
		name = "UFORing",
		size = Vector3.new(23.5, 0.7, 23.5),
		position = ufoPos,
		color = Color3.fromRGB(115, 255, 168),
		material = Enum.Material.Neon,
		canCollide = false,
		parent = lmFolder,
	})
	ufoRing.Shape = Enum.PartType.Cylinder
	ufoRing.CFrame = CFrame.new(ufoPos) * CFrame.Angles(0, 0, math.rad(90))

	-- 3) Ancient Guardian Obelisk & Ruins (West-Central sector)
	local ruinPos = center + Vector3.new(-125, 0, 20)
	makePart({ name = "ObeliskBase", size = Vector3.new(12, 2.5, 12), position = ruinPos + Vector3.new(0, 1.25, 0), color = Color3.fromRGB(184, 148, 96), material = Enum.Material.Sandstone, parent = lmFolder })
	makePart({ name = "ObeliskShaft", size = Vector3.new(5.5, 14, 5.5), position = ruinPos + Vector3.new(0, 9.5, 0), color = Color3.fromRGB(198, 162, 108), material = Enum.Material.Sandstone, parent = lmFolder })
	makePart({ name = "ObeliskTip", size = Vector3.new(4, 2.5, 4), position = ruinPos + Vector3.new(0, 17.7, 0), color = Color3.fromRGB(255, 214, 84), material = Enum.Material.Neon, parent = lmFolder })

	-- 4) Buried Oasis Pool & Palm (East-Central sector — provides a bonus shade spot once uncovered!)
	local oasisPos = center + Vector3.new(115, 0, 35)
	makePart({ name = "OasisRim", size = Vector3.new(24, 1.4, 24), position = oasisPos + Vector3.new(0, 0.7, 0), color = Color3.fromRGB(178, 148, 102), material = Enum.Material.Sandstone, parent = lmFolder })
	local oWater = makePart({ name = "OasisWater", size = Vector3.new(20, 0.8, 20), position = oasisPos + Vector3.new(0, 1.0, 0), color = Color3.fromRGB(52, 206, 230), material = Enum.Material.Glass, canCollide = false, parent = lmFolder })
	oWater.Transparency = 0.2
	makePart({ name = "OasisPalmTrunk", size = Vector3.new(1.5, 15, 1.5), position = oasisPos + Vector3.new(-8, 7.5, -8), color = Color3.fromRGB(122, 84, 50), material = Enum.Material.Wood, parent = lmFolder })
	makePart({ name = "OasisPalmCanopyA", size = Vector3.new(14, 0.9, 5), position = oasisPos + Vector3.new(-8, 15.2, -8), color = Color3.fromRGB(68, 178, 78), material = Enum.Material.Grass, parent = lmFolder })
	makePart({ name = "OasisPalmCanopyB", size = Vector3.new(5, 0.9, 14), position = oasisPos + Vector3.new(-8, 15.2, -8), color = Color3.fromRGB(78, 192, 86), material = Enum.Material.Grass, parent = lmFolder })
	table.insert(shadeZones, {
		minX = oasisPos.X - 13,
		maxX = oasisPos.X + 13,
		minZ = oasisPos.Z - 13,
		maxZ = oasisPos.Z + 13,
	})
end

local function buildSaharaWorld(yieldChunks: boolean?)
	Workspace.Terrain:Clear()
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

	-- Low sandstone boundary walls around the desert
	local wallColor = Color3.fromRGB(186, 146, 94)
	local halfX = spanX * 0.5 + 10
	local halfZ = spanZ * 0.5 + 10
	makePart({ name = "WallN", size = Vector3.new(spanX + 22, 8, 2), position = center + Vector3.new(0, 4, -halfZ), color = wallColor, material = Enum.Material.Sandstone, parent = mapFolder })
	makePart({ name = "WallS", size = Vector3.new(spanX + 22, 8, 2), position = center + Vector3.new(0, 4, halfZ), color = wallColor, material = Enum.Material.Sandstone, parent = mapFolder })
	makePart({ name = "WallW", size = Vector3.new(2, 8, spanZ + 22), position = center + Vector3.new(-halfX, 4, 0), color = wallColor, material = Enum.Material.Sandstone, parent = mapFolder })
	makePart({ name = "WallE", size = Vector3.new(2, 8, spanZ + 22), position = center + Vector3.new(halfX, 4, 0), color = wallColor, material = Enum.Material.Sandstone, parent = mapFolder })

	-- Rolling Dunes Grid (fills entire Sahara; basecamp rests on a leveled sand plateau)
	local basecampFolder = Instance.new("Folder")
	basecampFolder.Name = "Basecamp"
	basecampFolder.Parent = mapFolder

	local dunesFolder = Instance.new("Folder")
	dunesFolder.Name = "Dunes"
	dunesFolder.Parent = mapFolder
	dunesFolderRef = dunesFolder

	table.clear(gridTiles)
	table.clear(physicsQueue)
	physicsHead = 1
	physicsTail = 0
	table.clear(physicsQueued)
	table.clear(shadeZones)
	table.clear(sectorTotals)
	table.clear(sectorCleared)
	totalWorldGrains = 0
	clearedWorldGrains = 0

	worldMinX = center.X - spanX * 0.5
	worldMinZ = center.Z - spanZ * 0.5
	local startX = worldMinX + SaharaConfig.TILE_SIZE * 0.5
	local startZ = worldMinZ + SaharaConfig.TILE_SIZE * 0.5
	gridOriginX = startX
	gridOriginZ = startZ

	local shopGridX = math.clamp(math.round((SaharaConfig.SHOP_STAND_POS.X - startX) / SaharaConfig.TILE_SIZE), 0, SaharaConfig.GRID_X - 1)
	local shopGridZ = math.clamp(math.round((SaharaConfig.SHOP_STAND_POS.Z - startZ) / SaharaConfig.TILE_SIZE), 0, SaharaConfig.GRID_Z - 1)
	local shopBaseY = computeRawDuneHeight(shopGridX, shopGridZ)
	computedShopPos = Vector3.new(SaharaConfig.SHOP_STAND_POS.X, shopBaseY, SaharaConfig.SHOP_STAND_POS.Z)

	local pavCenterX = computedShopPos.X - 2
	local pavCenterZ = computedShopPos.Z - 4.5
	table.insert(shadeZones, {
		minX = pavCenterX - 54,
		maxX = pavCenterX + 31,
		minZ = pavCenterZ - 14,
		maxZ = pavCenterZ + 14,
	})

	computedSpawnPos = Vector3.new(SaharaConfig.BASECAMP_SPAWN_POS.X, shopBaseY + 3.8, SaharaConfig.BASECAMP_SPAWN_POS.Z)
	makePart({
		name = "BasecampSpawnPad",
		size = Vector3.new(10, 0.2, 10),
		position = Vector3.new(computedSpawnPos.X, shopBaseY + 0.1, computedSpawnPos.Z),
		color = Color3.fromRGB(224, 189, 130),
		material = Enum.Material.Sandstone,
		parent = basecampFolder,
	})

	for gx = 0, SaharaConfig.GRID_X - 1 do
		gridTiles[gx] = {}
		for gz = 0, SaharaConfig.GRID_Z - 1 do
			local wx = startX + gx * SaharaConfig.TILE_SIZE
			local wz = startZ + gz * SaharaConfig.TILE_SIZE

			local sdx = wx - pavCenterX
			local sdz = wz - pavCenterZ
			local isProtected = (sdx * sdx + sdz * sdz) <= (SaharaConfig.SHOP_PROTECT_RADIUS * SaharaConfig.SHOP_PROTECT_RADIUS)
			local height = if isProtected then shopBaseY else computeRawDuneHeight(gx, gz)
			local tileData = createSandTile(gx, gz, wx, wz, height, isProtected)
			if not isProtected then
				totalWorldGrains += tileData.hp
				local sIdx = getSectorIndex(gx, gz)
				sectorTotals[sIdx] = (sectorTotals[sIdx] or 0) + tileData.hp
			end
		end
	end

	for cx = 0, SaharaConfig.GRID_X - 1, 28 do
		for cz = 0, SaharaConfig.GRID_Z - 1, 28 do
			syncTerrainRegion(cx, cx + 27, cz, cz + 27)
			if yieldChunks then
				task.wait()
			end
		end
	end

	buildShopStand(basecampFolder, computedShopPos)
	buildBuriedLandmarks(mapFolder)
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
	local sIdx = getSectorIndex(tile.gx, tile.gz)
	sectorCleared[sIdx] = (sectorCleared[sIdx] or 0) + taken

	if tile.hp <= 0 then
		if gridTiles[tile.gx] then
			gridTiles[tile.gx][tile.gz] = nil
		end
		tile.height = 0
		if tile.sparklePart then
			tile.sparklePart:Destroy()
			tile.sparklePart = nil
		end
	else
		local ratio = tile.hp / tile.maxHp
		local newHeight = math.max(0.25, tile.origHeight * ratio)
		tile.height = newHeight
		if tile.sparklePart then
			tile.sparklePart.Position = Vector3.new(tile.pos.X, newHeight + 0.3, tile.pos.Z)
		end
	end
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
	if typeof(data.carriedGrains) == "number" then
		state.carriedGrains = math.max(0, math.floor(data.carriedGrains))
	end
	if typeof(data.carriedPanels) == "table" then
		state.carriedPanels = data.carriedPanels
	end
	if typeof(data.conveyorPanels) == "table" then
		state.conveyorPanels = data.conveyorPanels
	end
	if typeof(data.smeltQueue) == "table" then
		state.smeltQueue = data.smeltQueue
	end
	if typeof(data.upgrades) == "table" then
		for k, v in pairs(data.upgrades) do
			if UpgradeConfig.STATS[k] and typeof(v) == "number" then
				state.upgrades[k] = math.clamp(v, 1, #UpgradeConfig.STATS[k].levels)
			end
		end
	end
	if typeof(data.equippedToolId) == "string" then
		state.equippedToolId = UpgradeConfig.GetToolById(data.equippedToolId).id
	end
	if typeof(data.toolLevels) == "table" then
		for k, v in pairs(data.toolLevels) do
			if typeof(v) == "number" then
				state.toolLevels[k] = math.clamp(v, 1, UpgradeConfig.MAX_TOOL_LEVEL)
			end
		end
	end
	state.toolLevels.bare_hands = math.max(1, state.toolLevels.bare_hands or 1)
	if (state.toolLevels[state.equippedToolId] or 0) < 1 then
		state.equippedToolId = "bare_hands"
	end
	if typeof(data.ownedVehicles) == "table" then
		for k, v in pairs(data.ownedVehicles) do
			if v == true then
				state.ownedVehicles[k] = true
			end
		end
	end
	if typeof(data.equippedVehicleId) == "string" and state.ownedVehicles[data.equippedVehicleId] then
		state.equippedVehicleId = data.equippedVehicleId
	end
	state.robuxLuckLevel = math.clamp(data.robuxLuckLevel or 0, 0, 5)
	state.robuxGlassPriceLevel = math.clamp(data.robuxGlassPriceLevel or 0, 0, 5)
	if typeof(data.discoveredRelics) == "table" then
		state.discoveredRelics = data.discoveredRelics
	end
	if typeof(data.equippedRelics) == "table" then
		state.equippedRelics = data.equippedRelics
		state.relicTotals = computeRelicTotals(state.equippedRelics)
	end
	state.coinRelicSlots = math.clamp(data.coinRelicSlots or 0, 0, 3)
	updatePrestigeBadge(player)
	updateEquippedTool(player)
	updateCarryContainerVisual(player)
	updateCarriedGlassVisual(player)
	updateRelicCharmsVisual(player)
	updateWalkSpeed(player)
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
		carriedGrains = state.carriedGrains,
		carriedPanels = state.carriedPanels,
		conveyorPanels = state.conveyorPanels,
		smeltQueue = state.smeltQueue,
		upgrades = state.upgrades,
		equippedToolId = state.equippedToolId,
		toolLevels = state.toolLevels,
		ownedVehicles = state.ownedVehicles,
		equippedVehicleId = state.equippedVehicleId,
		robuxLuckLevel = state.robuxLuckLevel,
		robuxGlassPriceLevel = state.robuxGlassPriceLevel,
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

function SaharaService.SetIsVip(player: Player, isVip: boolean)
	local state = playerStates[player]
	if state then
		state.isVip = isVip
		updatePrestigeBadge(player)
		updateWalkSpeed(player)
		pushPlayerStats(player)
	end
end

function SaharaService.AddRobuxBoostLevel(player: Player, boostId: string)
	local state = playerStates[player]
	if not state then
		return
	end
	if boostId == "luck_boost" then
		state.robuxLuckLevel = math.clamp(state.robuxLuckLevel + 1, 0, 5)
	elseif boostId == "glass_price_boost" then
		state.robuxGlassPriceLevel = math.clamp(state.robuxGlassPriceLevel + 1, 0, 5)
	end
	pushPlayerStats(player)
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

	-- Warm Sahara desert lighting & smooth sand colors
	Workspace.Terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(234, 198, 124))
	Workspace.Terrain:SetMaterialColor(Enum.Material.Sandstone, Color3.fromRGB(196, 162, 108))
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

	local lastUnstuckTime: { [Player]: number } = {}

	local function safeTeleportCharacter(char: Model, targetPos: Vector3)
		local hrp = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.Sit = false
			hum.PlatformStand = false
		end
		if hrp then
			hrp.AssemblyLinearVelocity = Vector3.zero
			hrp.AssemblyAngularVelocity = Vector3.zero
		end
		char:PivotTo(CFrame.new(targetPos))
	end

	local function onCharacterSpawned(player: Player, char: Model)
		local hrp = char:WaitForChild("HumanoidRootPart", 5)
		if not hrp or not char.Parent then
			return
		end
		task.defer(function()
			if not char.Parent or player.Parent ~= Players then
				return
			end
			updatePrestigeBadge(player)
			updateEquippedTool(player)
			updateCarryContainerVisual(player)
			updateCarriedGlassVisual(player)
			updateUmbrellaVisual(player)
			updateRelicCharmsVisual(player)
			updateVehicleVisual(player)
			updateWalkSpeed(player)
			local st = playerStates[player]
			if st and st.inSahara then
				safeTeleportCharacter(char, computedSpawnPos)
			end
		end)
	end

	local function initPlayer(player: Player)
		player.CharacterAdded:Connect(function(char: Model)
			onCharacterSpawned(player, char)
		end)
		if not playerStates[player] then
			local autoEnter = false
			local okJoin, joinData = pcall(function()
				return player:GetJoinData()
			end)
			if okJoin and typeof(joinData) == "table" and typeof(joinData.TeleportData) == "table" and joinData.TeleportData.fromLobby == true then
				autoEnter = true
			end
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
				inSahara = autoEnter,
				lastScoop = 0,
				robuxSmeltMult = 1,
				heat = 0,
				waterSips = 0,
				inShade = true,
				hasUmbrella = false,
				nextPanelId = 1,
				equippedToolId = "bare_hands",
				toolLevels = { bare_hands = 1 },
				ownedVehicles = {},
				equippedVehicleId = nil,
				inVehicle = false,
				isVip = false,
				robuxLuckLevel = 0,
				robuxGlassPriceLevel = 0,
				upgrades = {
					MaxCarry = 1,
					WalkSpeed = 1,
					ScoopCooldown = 1,
					GlassValue = 1,
					GlassSellBonus = 1,
					FurnaceSpeed = 1,
					FurnaceTier = 1,
					ScoopRadius = 1,
					WaterCanteen = 1,
				},
				relicTotals = computeRelicTotals({}),
				lastHudTickSig = "",
			}
		end
		if player.Character then
			task.spawn(onCharacterSpawned, player, player.Character)
		end
		task.defer(function()
			pushPlayerStats(player)
			pushSaharaProgress(player)
			if activeGlobalEvent then
				remotes.GlobalEventUpdated:FireClient(player, {
					id = activeGlobalEvent.id,
					name = activeGlobalEvent.name,
					remaining = math.max(0, math.ceil(activeEventEndsAt - os.clock())),
				})
			end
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
		lastUnstuckTime[player] = nil
		task.defer(recomputeAllFriends)
	end)

	remotes.ScoopSand.OnServerEvent:Connect(function(player: Player, hitPos: any)
		if typeof(hitPos) ~= "Vector3" then
			return
		end
		local state = playerStates[player]
		if not state or not state.inSahara then
			return
		end

		local cooldown = getEffectiveCooldown(state)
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

		local toolDef = UpgradeConfig.GetToolById(state.equippedToolId)
		local archetype = if state.inVehicle then "vacuum" else toolDef.archetype
		local radius = getUpgradeValue(state, "ScoopRadius")
		-- Pushers naturally sweep a wider swath even before ScoopRadius upgrades
		if archetype == "pusher" then
			radius = math.max(radius, 8)
		end

		local dx = hitPos.X - hrp.Position.X
		local dz = hitPos.Z - hrp.Position.Z
		local dy = math.abs(hitPos.Y - hrp.Position.Y)
		local maxReach = SaharaConfig.PLAYER_REACH_STUDS + radius + 5
		if (dx * dx + dz * dz) > (maxReach * maxReach) or dy > 18 then
			return
		end

		local vx = math.clamp(math.floor((hitPos.X - worldMinX) / VOXEL_SIZE), 0, SaharaConfig.GRID_X - 1)
		local vz = math.clamp(math.floor((hitPos.Z - worldMinZ) / VOXEL_SIZE), 0, SaharaConfig.GRID_Z - 1)
		local target = if gridTiles[vx] then gridTiles[vx][vz] else nil
		if not target or target.protected or target.hp <= 0 then
			local bestDist = math.huge
			for ox = -1, 1 do
				for oz = -1, 1 do
					local col = gridTiles[vx + ox]
					local cand = if col then col[vz + oz] else nil
					if cand and not cand.protected and cand.hp > 0 then
						local d = (cand.pos.X - hitPos.X) ^ 2 + (cand.pos.Z - hitPos.Z) ^ 2
						if d < bestDist then
							bestDist = d
							target = cand
						end
					end
				end
			end
		end
		if not target or target.protected or target.hp <= 0 then
			return
		end

		local maxCarry = getEffectiveMaxCarry(state)
		local remainingSpace = maxCarry - state.carriedGrains
		if remainingSpace <= 0 then
			return
		end

		state.lastScoop = now
		local power = getEffectiveScoopPower(state)
		local goldenGrainsTaken = 0
		local primaryTaken = applyDamageToTile(target, math.min(power, remainingSpace))
		local totalTaken = primaryTaken
		if target.golden and primaryTaken > 0 then
			goldenGrainsTaken += primaryTaken
		end
		local minGx, maxGx = target.gx, target.gx
		local minGz, maxGz = target.gz, target.gz

		if radius > 0 and totalTaken < remainingSpace then
			local targetX = target.pos.X
			local targetZ = target.pos.Z
			local rSq = radius * radius
			local rCells = math.ceil(radius / VOXEL_SIZE)
			local neighbors: { { tile: TileData, dSq: number } } = {}
			local startGx = math.max(0, target.gx - rCells)
			local endGx = math.min(SaharaConfig.GRID_X - 1, target.gx + rCells)
			local startGz = math.max(0, target.gz - rCells)
			local endGz = math.min(SaharaConfig.GRID_Z - 1, target.gz + rCells)
			for ngx = startGx, endGx do
				local col = gridTiles[ngx]
				if col then
					for ngz = startGz, endGz do
						local other = col[ngz]
						if other and other ~= target and other.hp > 0 and not other.protected then
							local ox = other.pos.X - targetX
							local oz = other.pos.Z - targetZ
							local dSq = ox * ox + oz * oz
							if dSq <= rSq then
								table.insert(neighbors, { tile = other, dSq = dSq })
							end
						end
					end
				end
			end
			table.sort(neighbors, function(a, b)
				return a.dSq < b.dSq
			end)
			for _, entry in ipairs(neighbors) do
				local other = entry.tile
				local left = remainingSpace - totalTaken
				if left <= 0 then
					break
				end
				local taken = applyDamageToTile(other, math.min(power, left))
				if taken > 0 then
					totalTaken += taken
					if other.golden then
						goldenGrainsTaken += taken
					end
					if other.gx < minGx then minGx = other.gx end
					if other.gx > maxGx then maxGx = other.gx end
					if other.gz < minGz then minGz = other.gz end
					if other.gz > maxGz then maxGz = other.gz end
				end
			end
		end

		if totalTaken > 0 then
			syncTerrainRegion(minGx - 1, maxGx + 1, minGz - 1, maxGz + 1)
			state.carriedGrains += totalTaken
			state.totalGrains += totalTaken
			-- Proportional golden sand bonus (prevents Bare Hands 1-grain per-scoop farming exploit)
			if goldenGrainsTaken > 0 then
				local eventLuck = if activeGlobalEvent then activeGlobalEvent.luckMult else 1
				local luckMult = (1 + state.robuxLuckLevel * 0.25) * (if state.isVip then 1.5 else 1) * eventLuck
				local bonusCoins = math.max(1, math.round(goldenGrainsTaken * 1.5 * SaharaService.GetCoinMultiplier(player) * luckMult))
				state.coins += bonusCoins
			end
			updateCarryContainerVisual(player)
			updateWalkSpeed(player)
			pushPlayerStats(player)
			progressDirty = true
			remotes.ScoopVFX:FireAllClients(player.UserId, hitPos, archetype)

			if totalWorldGrains > 0 and clearedWorldGrains >= totalWorldGrains then
				buildSaharaWorld(true)
				pushSaharaProgress(nil)
				for p, pState in pairs(playerStates) do
					if pState.inSahara then
						local pChar = p.Character
						if pChar then
							safeTeleportCharacter(pChar, computedSpawnPos)
						end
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
		if key == "MaxCarry" or key == "WalkSpeed" then
			if key == "MaxCarry" then
				updateCarryContainerVisual(player)
			end
			updateWalkSpeed(player)
		end
		pushPlayerStats(player)
	end)

	remotes.BuyOrUpgradeTool.OnServerEvent:Connect(function(player: Player, toolId: any)
		if typeof(toolId) ~= "string" then
			return
		end
		local state = playerStates[player]
		if not state or not state.inSahara then
			return
		end
		local def = UpgradeConfig.GetToolById(toolId)
		if def.id ~= toolId then
			return
		end
		local curLvl = state.toolLevels[toolId] or 0
		if curLvl >= UpgradeConfig.MAX_TOOL_LEVEL then
			return
		end
		local cost = UpgradeConfig.GetToolUpgradeCost(toolId, curLvl)
		if not cost or state.coins < cost then
			return
		end
		state.coins -= cost
		state.toolLevels[toolId] = curLvl + 1
		if curLvl == 0 then
			state.equippedToolId = toolId
			updateEquippedTool(player)
		end
		pushPlayerStats(player)
	end)

	remotes.BuyVehicle.OnServerEvent:Connect(function(player: Player, vehicleId: any)
		if typeof(vehicleId) ~= "string" then
			return
		end
		local state = playerStates[player]
		local veh = VehicleConfig.GetById(vehicleId)
		if not state or not state.inSahara or not veh then
			return
		end
		if state.ownedVehicles[vehicleId] then
			state.equippedVehicleId = vehicleId
			state.inVehicle = true
			updateVehicleVisual(player)
			updateEquippedTool(player)
			updateCarryContainerVisual(player)
			updateUmbrellaVisual(player)
			updateWalkSpeed(player)
			pushPlayerStats(player)
			return
		end
		if state.coins < veh.cost then
			return
		end
		state.coins -= veh.cost
		state.ownedVehicles[vehicleId] = true
		state.equippedVehicleId = vehicleId
		state.inVehicle = true
		updateVehicleVisual(player)
		updateEquippedTool(player)
		updateCarryContainerVisual(player)
		updateUmbrellaVisual(player)
		updateWalkSpeed(player)
		pushPlayerStats(player)
		remotes.NotifyToast:FireClient(player, string.format("Purchased & entered %s!", veh.name))
	end)

	remotes.ToggleVehicle.OnServerEvent:Connect(function(player: Player, vehicleId: any)
		local state = playerStates[player]
		if not state or not state.inSahara then
			return
		end
		if typeof(vehicleId) == "string" and state.ownedVehicles[vehicleId] then
			if state.inVehicle and state.equippedVehicleId == vehicleId then
				state.inVehicle = false
			else
				state.equippedVehicleId = vehicleId
				state.inVehicle = true
			end
		elseif state.equippedVehicleId and state.ownedVehicles[state.equippedVehicleId] then
			state.inVehicle = not state.inVehicle
		else
			return
		end
		updateVehicleVisual(player)
		updateEquippedTool(player)
		updateCarryContainerVisual(player)
		updateUmbrellaVisual(player)
		updateWalkSpeed(player)
		pushPlayerStats(player)
	end)

	remotes.EquipTool.OnServerEvent:Connect(function(player: Player, toolId: any)
		if typeof(toolId) ~= "string" then
			return
		end
		local state = playerStates[player]
		if not state or not state.inSahara then
			return
		end
		if (state.toolLevels[toolId] or 0) < 1 then
			return
		end
		state.equippedToolId = toolId
		updateEquippedTool(player)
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
		state.equippedToolId = "bare_hands"
		state.toolLevels = { bare_hands = 1 }
		table.clear(state.ownedVehicles)
		state.equippedVehicleId = nil
		state.inVehicle = false
		state.prestige += 1
		updatePrestigeBadge(player)
		updateVehicleVisual(player)
		updateEquippedTool(player)
		updateCarryContainerVisual(player)
		updateCarriedGlassVisual(player)
		updateUmbrellaVisual(player)
		updateWalkSpeed(player)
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
			safeTeleportCharacter(char, LobbyConfig.LOBBY_SPAWN_POS)
		end
		pushPlayerStats(player)
	end)

	remotes.Unstuck.OnServerEvent:Connect(function(player: Player)
		local now = os.clock()
		local last = lastUnstuckTime[player] or 0
		local rem = 5 - (now - last)
		if rem > 0 then
			remotes.NotifyToast:FireClient(player, string.format("Unstuck ready in %.1fs...", rem))
			return
		end
		local char = player.Character
		if not char then
			return
		end
		lastUnstuckTime[player] = now
		local state = playerStates[player]
		if state and state.inSahara then
			safeTeleportCharacter(char, computedSpawnPos)
			remotes.NotifyToast:FireClient(player, "Unstuck! Returned safely to Basecamp.")
		else
			safeTeleportCharacter(char, LobbyConfig.LOBBY_SPAWN_POS)
		end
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
		state.relicTotals = computeRelicTotals(state.equippedRelics)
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
				state.relicTotals = computeRelicTotals(state.equippedRelics)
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
			remotes.NotifyToast:FireClient(player, "Canteen empty! Return to Basecamp Shade to refill.")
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

				local hrpPos = hrp.Position

				-- Garage Deposit Bay or Furnace Auto-Deposit Zone
				if state.carriedGrains > 0 then
					local gdx = hrpPos.X - computedGarageDepositPos.X
					local gdz = hrpPos.Z - computedGarageDepositPos.Z
					local ddx = hrpPos.X - computedDepositPos.X
					local ddz = hrpPos.Z - computedDepositPos.Z
					local inGarage = (gdx * gdx + gdz * gdz) <= GARAGE_DEPOSIT_RADIUS_SQ
					local inDeposit = (not inGarage) and ((ddx * ddx + ddz * ddz) <= DEPOSIT_ZONE_RADIUS_SQ)
					if inGarage or inDeposit then
						local totalSand = state.carriedGrains
						state.carriedGrains = 0
						table.insert(state.smeltQueue, { sand = totalSand, tierId = GlassConfig.GetTierForSand(totalSand).id })
						updateCarryContainerVisual(player)
						updateWalkSpeed(player)
						pushPlayerStats(player)
						remotes.NotifyToast:FireClient(
							player,
							if inGarage
								then string.format("Garage piped %d sand straight into the Furnace!", totalSand)
								else string.format("Auto-deposited %d sand into the Furnace!", totalSand)
						)
					end
				end

				if state.hasUmbrella then
					state.heat = 0
					state.inShade = true
				else
					local inZone = false
					for _, zone in ipairs(shadeZones) do
						if hrpPos.X >= zone.minX and hrpPos.X <= zone.maxX and hrpPos.Z >= zone.minZ and hrpPos.Z <= zone.maxZ then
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
						local vehMult = if state.inVehicle then SaharaConfig.VEHICLE_HEAT_MULT else 1
						local eventHeat = if activeGlobalEvent then activeGlobalEvent.heatMult else 1
						state.heat = math.min(100, state.heat + SaharaConfig.HEAT_GAIN_PER_SEC * 0.25 * (1 - resist) * vehMult * eventHeat)
						if state.heat >= 100 then
							local droppedPos = hrp.Position
							local droppedAmount = state.carriedGrains
							state.heat = 0
							state.carriedGrains = 0
							updateCarryContainerVisual(player)
							updateWalkSpeed(player)
							safeTeleportCharacter(char, computedSpawnPos)
							pushPlayerStats(player)
							if droppedAmount > 0 then
								local ownerId = player.UserId
								local sack = Instance.new("Part")
								sack.Name = "DroppedSandSack_" .. tostring(ownerId)
								sack.Size = Vector3.new(2.2, 1.8, 2.2)
								sack.Position = droppedPos + Vector3.new(0, 0.5, 0)
								sack.Color = Color3.fromRGB(235, 198, 112)
								sack.Material = Enum.Material.Fabric
								sack.Anchored = true
								sack.CanCollide = false
								sack.Parent = Workspace
								local sLight = Instance.new("PointLight")
								sLight.Color = Color3.fromRGB(255, 214, 92)
								sLight.Brightness = 2
								sLight.Range = 14
								sLight.Parent = sack
								local sPrompt = Instance.new("ProximityPrompt")
								sPrompt.KeyboardKeyCode = Enum.KeyCode.E
								sPrompt.ActionText = string.format("Recover %d Sand", droppedAmount)
								sPrompt.ObjectText = player.Name .. "'s Dropped Sand"
								sPrompt.HoldDuration = 0
								sPrompt.MaxActivationDistance = 12
								sPrompt.RequiresLineOfSight = false
								sPrompt.Parent = sack
								local recovered = false
								sPrompt.Triggered:Connect(function(claimer: Player)
									if recovered or claimer.UserId ~= ownerId then
										return
									end
									local cState = playerStates[claimer]
									if not cState or not cState.inSahara then
										return
									end
									recovered = true
									local maxC = getEffectiveMaxCarry(cState)
									local space = math.max(0, maxC - cState.carriedGrains)
									local take = math.min(space, droppedAmount)
									cState.carriedGrains += take
									updateCarryContainerVisual(claimer)
									updateWalkSpeed(claimer)
									pushPlayerStats(claimer)
									remotes.NotifyToast:FireClient(claimer, string.format("Recovered %d sand from your dropped sack!", take))
									sack:Destroy()
								end)
								task.delay(120, function()
									if sack.Parent then
										sack:Destroy()
									end
								end)
								remotes.NotifyToast:FireClient(player, string.format("HEATSTROKE! Rescued to Basecamp — run back to recover your %d sand!", droppedAmount))
							else
								remotes.NotifyToast:FireClient(player, "HEATSTROKE! You were rescued back to Basecamp Shade!")
							end
						end
					end
				end

				-- Push lightweight HUD tick only when heat, shade, water, smelt, or sector changed
				pushHudTick(player, hrpPos)
			end
		end
	end)

	-- Throttled world progress broadcaster (max 4 Hz instead of every single scoop)
	task.spawn(function()
		while true do
			task.wait(0.25)
			if progressDirty then
				progressDirty = false
				pushSaharaProgress(nil)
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
						local luckBonus = state.robuxLuckLevel + (if state.isVip then 2 else 0) + (if activeGlobalEvent and activeGlobalEvent.luckMult > 1 then 3 else 0)
						local rarity = GlassConfig.RollRarity(getUpgradeValue(state, "FurnaceTier") + luckBonus)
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
					end
				end
			end
		end
	end)

	-- Server-wide Random Events loop (4x Luck, 2x Glass Sell, 2x Furnace, Cool Breeze)
	task.spawn(function()
		task.wait(45)
		while true do
			local ev = GLOBAL_EVENTS[math.random(1, #GLOBAL_EVENTS)]
			local duration = 90
			activeGlobalEvent = ev
			activeEventEndsAt = os.clock() + duration
			remotes.GlobalEventUpdated:FireAllClients({
				id = ev.id,
				name = ev.name,
				remaining = duration,
			})
			for p, st in pairs(playerStates) do
				if st.inSahara then
					remotes.NotifyToast:FireClient(p, "RANDOM EVENT: " .. ev.name .. " (90s)")
				end
			end
			task.wait(duration)
			activeGlobalEvent = nil
			remotes.GlobalEventUpdated:FireAllClients(nil)
			task.wait(math.random(150, 210))
		end
	end)

	-- Angle-of-repose sand falling physics loop
	task.spawn(function()
		local dirs = { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }
		while true do
			task.wait(0.12)
			local processed = 0
			local dirty = false
			local minGx, maxGx = SaharaConfig.GRID_X - 1, 0
			local minGz, maxGz = SaharaConfig.GRID_Z - 1, 0
			while physicsHead <= physicsTail and processed < 24 do
				local cell = physicsQueue[physicsHead]
				physicsQueue[physicsHead] = nil :: any
				physicsHead += 1
				physicsQueued[cell.gx * 1024 + cell.gz] = nil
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
							if gridTiles[bestNeighbor.gx] then
								gridTiles[bestNeighbor.gx][bestNeighbor.gz] = nil
							end
							bestNeighbor.height = 0
							if bestNeighbor.sparklePart then
								bestNeighbor.sparklePart:Destroy()
								bestNeighbor.sparklePart = nil
							end
						else
							local nH = math.max(0.25, bestNeighbor.hp / SaharaConfig.GRAINS_PER_STUD)
							bestNeighbor.height = nH
							bestNeighbor.origHeight = nH
							bestNeighbor.maxHp = math.max(bestNeighbor.maxHp, bestNeighbor.hp)
							if bestNeighbor.sparklePart then
								bestNeighbor.sparklePart.Position = Vector3.new(bestNeighbor.pos.X, nH + 0.3, bestNeighbor.pos.Z)
							end
						end

						-- Add grains into lower cell (re-spawn if previously dug to 0)
						local wx = gridOriginX + cell.gx * SaharaConfig.TILE_SIZE
						local wz = gridOriginZ + cell.gz * SaharaConfig.TILE_SIZE
						if lowTile and lowTile.hp > 0 then
							lowTile.hp += transferGrains
							local lH = math.max(0.25, lowTile.hp / SaharaConfig.GRAINS_PER_STUD)
							lowTile.height = lH
							lowTile.origHeight = lH
							lowTile.maxHp = math.max(lowTile.maxHp, lowTile.hp)
							if lowTile.sparklePart then
								lowTile.sparklePart.Position = Vector3.new(wx, lH + 0.3, wz)
							end
						else
							local lH = math.max(0.25, transferGrains / SaharaConfig.GRAINS_PER_STUD)
							createSandTile(cell.gx, cell.gz, wx, wz, lH, false, transferGrains)
						end

						dirty = true
						minGx = math.min(minGx, bestNeighbor.gx, cell.gx)
						maxGx = math.max(maxGx, bestNeighbor.gx, cell.gx)
						minGz = math.min(minGz, bestNeighbor.gz, cell.gz)
						maxGz = math.max(maxGz, bestNeighbor.gz, cell.gz)

						enqueuePhysicsAround(bestNeighbor.gx, bestNeighbor.gz)
						enqueuePhysicsAround(cell.gx, cell.gz)

						local now = os.clock()
						if now - lastSlideVfxTime >= 0.08 then
							lastSlideVfxTime = now
							remotes.SandSlideVFX:FireAllClients(fromTop)
						end
					end
				end
			end
			if physicsHead > physicsTail then
				table.clear(physicsQueue)
				physicsHead = 1
				physicsTail = 0
			end
			if dirty then
				syncTerrainRegion(minGx - 1, maxGx + 1, minGz - 1, maxGz + 1)
			end
		end
	end)
end

return SaharaService
