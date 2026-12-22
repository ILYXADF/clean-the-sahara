--!strict

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

export type PlayerSaveData = {
	coins: number,
	totalGrains: number,
	prestige: number,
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
local saharaServiceRef: any = nil
local monetizationServiceRef: any = nil

local function getDefaultData(): PlayerSaveData
	return {
		coins = 0,
		totalGrains = 0,
		prestige = 0,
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
	local keys = {}
	for k, v in pairs(receipts) do
		if v then
			table.insert(keys, k)
		end
	end
	if #keys <= 50 then
		return receipts
	end
	local trimmed: { [string]: boolean } = {}
	for i = #keys - 49, #keys do
		trimmed[keys[i]] = true
	end
	return trimmed
end

local function buildSavePayload(player: Player): PlayerSaveData
	local data = getDefaultData()
	if saharaServiceRef and saharaServiceRef.ExportPlayerData then
		local exported = saharaServiceRef.ExportPlayerData(player)
		if exported then
			data.coins = exported.coins or 0
			data.totalGrains = exported.totalGrains or 0
			data.prestige = exported.prestige or 0
			data.upgrades = exported.upgrades or data.upgrades
			data.equippedToolId = exported.equippedToolId or "bare_hands"
			data.toolLevels = exported.toolLevels or { bare_hands = 1 }
			data.ownedVehicles = exported.ownedVehicles or {}
			data.equippedVehicleId = exported.equippedVehicleId
			data.robuxLuckLevel = exported.robuxLuckLevel or 0
			data.robuxGlassPriceLevel = exported.robuxGlassPriceLevel or 0
			data.discoveredRelics = exported.discoveredRelics or {}
			data.equippedRelics = exported.equippedRelics or {}
			data.coinRelicSlots = exported.coinRelicSlots or 0
		end
	end
	if monetizationServiceRef then
		data.ownedPasses = monetizationServiceRef.GetOwnedPasses(player)
		data.processedReceipts = trimReceipts(monetizationServiceRef.GetProcessedReceipts(player))
	end
	return data
end

function DataService.LoadProfile(player: Player)
	if loadedProfiles[player] then
		return
	end
	local key = "player_" .. tostring(player.UserId)
	local data = getDefaultData()

	if store then
		local ok, result = pcall(function()
			return (store :: DataStore):GetAsync(key)
		end)
		if ok and typeof(result) == "table" then
			data.coins = result.coins or 0
			data.totalGrains = result.totalGrains or 0
			data.prestige = result.prestige or 0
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
		elseif not ok and not warnedApiDisabled then
			warnedApiDisabled = true
			warn("[DataService] DataStore read failed (enable Studio API Services for saving):", result)
		end
	end

	loadedProfiles[player] = true
	if saharaServiceRef and saharaServiceRef.ApplySavedData then
		saharaServiceRef.ApplySavedData(player, data)
	end
	if monetizationServiceRef then
		monetizationServiceRef.ApplySavedData(player, data.ownedPasses, data.processedReceipts)
	end
end

function DataService.SaveProfile(player: Player)
	if not loadedProfiles[player] or not store then
		return
	end
	local key = "player_" .. tostring(player.UserId)
	local payload = buildSavePayload(player)
	local ok, err = pcall(function()
		(store :: DataStore):SetAsync(key, payload)
	end)
	if not ok and not warnedApiDisabled then
		warnedApiDisabled = true
		warn("[DataService] DataStore write failed:", err)
	end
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
		task.spawn(DataService.LoadProfile, p)
	end
	Players.PlayerAdded:Connect(function(player: Player)
		task.spawn(DataService.LoadProfile, player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		DataService.SaveProfile(player)
		loadedProfiles[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(60)
			for _, p in ipairs(Players:GetPlayers()) do
				DataService.SaveProfile(p)
			end
		end
	end)

	game:BindToClose(function()
		for _, p in ipairs(Players:GetPlayers()) do
			DataService.SaveProfile(p)
		end
	end)
end

return DataService
