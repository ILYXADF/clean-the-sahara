--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

export type PlayerSaveData = {
	coins: number,
	totalGrains: number,
	prestige: number,
	carriedGrains: number,
	carriedPanels: { any },
	conveyorPanels: { any },
	smeltQueue: { any },
	upgrades: { [string]: number },
	equippedToolId: string,
	toolLevels: { [string]: number },
	ownedVehicles: { [string]: boolean },
	equippedVehicleId: string?,
	robuxLuckLevel: number,
	robuxGlassPriceLevel: number,
	discoveredRelics: { [string]: boolean },
	equippedRelics: { string },
	coinRelicSlots: number,
	ownedPasses: { [string]: boolean },
	processedReceipts: { [string]: boolean },
}

local DataService = {}

local STORE_NAME = "CleanTheSahara_v1"
local store: DataStore? = nil
local warnedApiDisabled = false
local loadedProfiles: { [Player]: boolean } = {}
local loadFailedProfiles: { [Player]: boolean } = {}
local savingProfiles: { [Player]: boolean } = {}
local saharaServiceRef: any = nil
local monetizationServiceRef: any = nil

local function getDefaultData(): PlayerSaveData
	return {
		coins = 0,
		totalGrains = 0,
		prestige = 0,
		carriedGrains = 0,
		carriedPanels = {},
		conveyorPanels = {},
		smeltQueue = {},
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
		equippedToolId = "bare_hands",
		toolLevels = { bare_hands = 1 },
		ownedVehicles = {},
		equippedVehicleId = nil,
		robuxLuckLevel = 0,
		robuxGlassPriceLevel = 0,
		discoveredRelics = {},
		equippedRelics = {},
		coinRelicSlots = 0,
		ownedPasses = {},
		processedReceipts = {},
	}
end

local function trimReceipts(receipts: { [string]: boolean }): { [string]: boolean }
	local count = 0
	for _, v in pairs(receipts) do
		if v then
			count += 1
		end
	end
	if count <= 50 then
		return receipts
	end
	local trimmed: { [string]: boolean } = {}
	local kept = 0
	for k, v in pairs(receipts) do
		if v then
			kept += 1
			if kept > count - 50 then
				trimmed[k] = true
			end
		end
	end
	return trimmed
end

local function buildSavePayload(player: Player): PlayerSaveData
	local exported = if saharaServiceRef and saharaServiceRef.ExportPlayerData
		then saharaServiceRef.ExportPlayerData(player)
		else nil
	local data: PlayerSaveData
	if exported then
		data = {
			coins = exported.coins or 0,
			totalGrains = exported.totalGrains or 0,
			prestige = exported.prestige or 0,
			carriedGrains = exported.carriedGrains or 0,
			carriedPanels = exported.carriedPanels or {},
			conveyorPanels = exported.conveyorPanels or {},
			smeltQueue = exported.smeltQueue or {},
			upgrades = exported.upgrades or getDefaultData().upgrades,
			equippedToolId = exported.equippedToolId or "bare_hands",
			toolLevels = exported.toolLevels or { bare_hands = 1 },
			ownedVehicles = exported.ownedVehicles or {},
			equippedVehicleId = exported.equippedVehicleId,
			robuxLuckLevel = exported.robuxLuckLevel or 0,
			robuxGlassPriceLevel = exported.robuxGlassPriceLevel or 0,
			discoveredRelics = exported.discoveredRelics or {},
			equippedRelics = exported.equippedRelics or {},
			coinRelicSlots = exported.coinRelicSlots or 0,
			ownedPasses = {},
			processedReceipts = {},
		}
	else
		data = getDefaultData()
	end
	if monetizationServiceRef then
		data.ownedPasses = monetizationServiceRef.GetOwnedPasses(player)
		data.processedReceipts = trimReceipts(monetizationServiceRef.GetProcessedReceipts(player))
	end
	return data
end

function DataService.IsLoaded(player: Player): boolean
	return loadedProfiles[player] == true
end

local function loadProfile(player: Player)
	if loadedProfiles[player] or loadFailedProfiles[player] then
		return
	end
	local key = "player_" .. tostring(player.UserId)
	local data = getDefaultData()
	local readOk = true

	if store then
		local ok, result = pcall(function()
			return (store :: DataStore):GetAsync(key)
		end)
		if ok and typeof(result) == "table" then
			data.coins = result.coins or 0
			data.totalGrains = result.totalGrains or 0
			data.prestige = result.prestige or 0
			data.carriedGrains = if typeof(result.carriedGrains) == "number" then result.carriedGrains else 0
			if typeof(result.carriedPanels) == "table" then
				data.carriedPanels = result.carriedPanels
			end
			if typeof(result.conveyorPanels) == "table" then
				data.conveyorPanels = result.conveyorPanels
			end
			if typeof(result.smeltQueue) == "table" then
				data.smeltQueue = result.smeltQueue
			end
			if typeof(result.upgrades) == "table" then
				for k, v in pairs(result.upgrades) do
					if typeof(v) == "number" then
						data.upgrades[k] = v
					end
				end
			end
			if typeof(result.equippedToolId) == "string" then
				data.equippedToolId = result.equippedToolId
			end
			if typeof(result.toolLevels) == "table" then
				for k, v in pairs(result.toolLevels) do
					if typeof(v) == "number" then
						data.toolLevels[k] = v
					end
				end
			end
			data.toolLevels.bare_hands = math.max(1, data.toolLevels.bare_hands or 1)
			if typeof(result.ownedVehicles) == "table" then
				for k, v in pairs(result.ownedVehicles) do
					if v == true then
						data.ownedVehicles[k] = true
					end
				end
			end
			if typeof(result.equippedVehicleId) == "string" then
				data.equippedVehicleId = result.equippedVehicleId
			end
			data.robuxLuckLevel = result.robuxLuckLevel or 0
			data.robuxGlassPriceLevel = result.robuxGlassPriceLevel or 0
			if typeof(result.discoveredRelics) == "table" then
				data.discoveredRelics = result.discoveredRelics
			end
			if typeof(result.equippedRelics) == "table" then
				data.equippedRelics = result.equippedRelics
			end
			data.coinRelicSlots = result.coinRelicSlots or 0
			if typeof(result.ownedPasses) == "table" then
				data.ownedPasses = result.ownedPasses
			end
			if typeof(result.processedReceipts) == "table" then
				data.processedReceipts = result.processedReceipts
			end
		elseif not ok then
			-- CRITICAL: Never mark a failed DataStore read as loaded, or SaveProfile would overwrite the player's real save!
			readOk = false
			loadFailedProfiles[player] = true
			if not warnedApiDisabled then
				warnedApiDisabled = true
				warn("[DataService] DataStore read failed (saving disabled for affected session to prevent data wipe):", result)
			end
		end
	end

	if readOk then
		loadedProfiles[player] = true
	end
	if saharaServiceRef and saharaServiceRef.ApplySavedData then
		saharaServiceRef.ApplySavedData(player, data)
	end
	if monetizationServiceRef then
		monetizationServiceRef.ApplySavedData(player, data.ownedPasses, data.processedReceipts)
	end
end

function DataService.SaveProfile(player: Player): boolean
	if not loadedProfiles[player] or loadFailedProfiles[player] or not store then
		return false
	end
	if savingProfiles[player] then
		return false
	end
	savingProfiles[player] = true
	local key = "player_" .. tostring(player.UserId)
	local payload = buildSavePayload(player)
	local ok, err = pcall(function()
		(store :: DataStore):UpdateAsync(key, function(oldData: any)
			if typeof(oldData) == "table" then
				-- Preserve any processed receipts from previous saves so purchases are never double-granted
				if typeof(oldData.processedReceipts) == "table" then
					for rKey, val in pairs(oldData.processedReceipts) do
						if val then
							payload.processedReceipts[rKey] = true
						end
					end
					payload.processedReceipts = trimReceipts(payload.processedReceipts)
				end
			end
			return payload
		end)
	end)
	savingProfiles[player] = nil
	if not ok and not warnedApiDisabled then
		warnedApiDisabled = true
		warn("[DataService] DataStore write failed:", err)
	end
	return ok
end

function DataService.Init(saharaService: any, monetizationService: any)
	saharaServiceRef = saharaService
	monetizationServiceRef = monetizationService

	local ok, ds = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = ds
	else
		warn("[DataService] Could not initialize DataStore:", ds)
	end

	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(loadProfile, p)
	end
	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(loadProfile, player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		DataService.SaveProfile(player)
		loadedProfiles[player] = nil
		loadFailedProfiles[player] = nil
		savingProfiles[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(60)
			for _, p in ipairs(Players:GetPlayers()) do
				task.spawn(DataService.SaveProfile, p)
			end
		end
	end)

	game:BindToClose(function()
		local players = Players:GetPlayers()
		local remaining = #players
		if remaining == 0 then
			return
		end
		for _, p in ipairs(players) do
			task.spawn(function()
				DataService.SaveProfile(p)
				remaining -= 1
			end)
		end
		local deadline = os.clock() + 20
		while remaining > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataService
