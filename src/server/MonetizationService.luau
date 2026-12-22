--!strict

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MonetizationConfig = require(Shared:WaitForChild("Config"):WaitForChild("MonetizationConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))

local MonetizationService = {}

local remotes: Remotes.RemoteMap
local saharaServiceRef: any = nil
local dataServiceRef: any = nil
local ownedPassesByPlayer: { [Player]: { [string]: boolean } } = {}
local processedReceiptsByPlayer: { [Player]: { [string]: boolean } } = {}

function MonetizationService.SetDataService(dataService: any)
	dataServiceRef = dataService
end

local function recomputeSmeltMult(player: Player)
	local owned = ownedPassesByPlayer[player]
	local bestMult = 1
	if owned then
		for _, pass in ipairs(MonetizationConfig.SMELT_PASSES) do
			if owned[pass.id] and pass.mult > bestMult then
				bestMult = pass.mult
			end
		end
	end
	if saharaServiceRef then
		saharaServiceRef.SetSmeltBoostMultiplier(player, bestMult)
		local hasUmbrella = if owned then owned["sun_umbrella"] == true else false
		saharaServiceRef.SetHasUmbrella(player, hasUmbrella)
		local rSlots = 0
		if owned then
			if owned["relic_slot_5"] then
				rSlots += 1
			end
			if owned["relic_slot_6"] then
				rSlots += 1
			end
		end
		if saharaServiceRef.SetRobuxRelicSlots then
			saharaServiceRef.SetRobuxRelicSlots(player, rSlots)
		end
		if saharaServiceRef.SetIsVip then
			saharaServiceRef.SetIsVip(player, if owned then owned["vip_pass"] == true else false)
		end
	end
end

function MonetizationService.GetOwnedPasses(player: Player): { [string]: boolean }
	return ownedPassesByPlayer[player] or {}
end

function MonetizationService.GetProcessedReceipts(player: Player): { [string]: boolean }
	return processedReceiptsByPlayer[player] or {}
end

function MonetizationService.ApplySavedData(player: Player, savedPasses: { [string]: boolean }?, savedReceipts: { [string]: boolean }?)
	if not ownedPassesByPlayer[player] then
		ownedPassesByPlayer[player] = {}
	end
	if savedPasses then
		for k, v in pairs(savedPasses) do
			if v then
				ownedPassesByPlayer[player][k] = true
			end
		end
	end
	if not processedReceiptsByPlayer[player] then
		processedReceiptsByPlayer[player] = {}
	end
	if savedReceipts then
		for k, v in pairs(savedReceipts) do
			if v then
				processedReceiptsByPlayer[player][k] = true
			end
		end
	end
	recomputeSmeltMult(player)
end

function MonetizationService.Init(saharaService: any)
	saharaServiceRef = saharaService
	remotes = Remotes.Get()

	local function onPlayerAdded(player: Player)
		ownedPassesByPlayer[player] = ownedPassesByPlayer[player] or {}
		processedReceiptsByPlayer[player] = processedReceiptsByPlayer[player] or {}

		task.spawn(function()
			for _, pass in ipairs(MonetizationConfig.SMELT_PASSES) do
				if pass.gamePassId > 0 then
					local ok, owns = pcall(function()
						return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.gamePassId)
					end)
					if ok and owns and ownedPassesByPlayer[player] then
						ownedPassesByPlayer[player][pass.id] = true
					end
				end
			end
			for _, pass in ipairs(MonetizationConfig.UTILITY_PASSES) do
				if pass.gamePassId > 0 then
					local ok, owns = pcall(function()
						return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.gamePassId)
					end)
					if ok and owns and ownedPassesByPlayer[player] then
						ownedPassesByPlayer[player][pass.id] = true
					end
				end
			end
			if player.Parent == Players then
				recomputeSmeltMult(player)
			end
		end)
	end

	for _, p in ipairs(Players:GetPlayers()) do
		onPlayerAdded(p)
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		ownedPassesByPlayer[player] = nil
		processedReceiptsByPlayer[player] = nil
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, gamePassId: number, wasPurchased: boolean)
		if not wasPurchased then
			return
		end
		local pass: any = MonetizationConfig.GetPassByGamePassId(gamePassId) or MonetizationConfig.GetUtilityPassByGamePassId(gamePassId)
		if pass then
			ownedPassesByPlayer[player] = ownedPassesByPlayer[player] or {}
			ownedPassesByPlayer[player][pass.id] = true
			recomputeSmeltMult(player)
			remotes.NotifyToast:FireClient(player, string.format("Unlocked %s!", pass.name))
		end
	end)

	MarketplaceService.ProcessReceipt = function(receiptInfo)
		local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
		if not player then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		-- Wait until player's DataStore profile has finished loading so saved data cannot overwrite this purchase
		if dataServiceRef and dataServiceRef.IsLoaded and not dataServiceRef.IsLoaded(player) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local function markReceiptOnce(): boolean
			local receipts = processedReceiptsByPlayer[player]
			if not receipts then
				receipts = {}
				processedReceiptsByPlayer[player] = receipts
			end
			local key = tostring(receiptInfo.PurchaseId)
			if receipts[key] then
				return false
			end
			receipts[key] = true
			return true
		end

		local boost = MonetizationConfig.GetBoostByProductId(receiptInfo.ProductId)
		if boost then
			if markReceiptOnce() then
				if saharaServiceRef.AddRobuxBoostLevel then
					saharaServiceRef.AddRobuxBoostLevel(player, boost.id)
				end
				if dataServiceRef and dataServiceRef.SaveProfile then
					dataServiceRef.SaveProfile(player)
				end
				remotes.NotifyToast:FireClient(player, string.format("Upgraded %s!", boost.name))
			end
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end

		local pack = MonetizationConfig.GetPackByProductId(receiptInfo.ProductId)
		if not pack then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		if markReceiptOnce() then
			saharaServiceRef.AddCoins(player, pack.coins)
			if dataServiceRef and dataServiceRef.SaveProfile then
				dataServiceRef.SaveProfile(player)
			end
			remotes.NotifyToast:FireClient(player, string.format("+%d Coins from %s!", pack.coins, pack.name))
		end

		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	remotes.BuyGamePass.OnServerEvent:Connect(function(player: Player, passId: any)
		if typeof(passId) ~= "string" then
			return
		end
		local smeltPass = MonetizationConfig.GetPassById(passId)
		local utilPass = if not smeltPass then MonetizationConfig.GetUtilityPassById(passId) else nil
		local pass: any = smeltPass or utilPass
		if not pass then
			return
		end

		local owned = ownedPassesByPlayer[player]
		if owned and owned[pass.id] then
			remotes.NotifyToast:FireClient(player, string.format("You already own %s!", pass.name))
			return
		end
		-- Prevent buying a lower-tier non-stacking smelt pass when a higher tier is already owned
		if smeltPass and saharaServiceRef and saharaServiceRef.GetPlayerState then
			local st = saharaServiceRef.GetPlayerState(player)
			if st and st.robuxSmeltMult >= smeltPass.mult then
				remotes.NotifyToast:FireClient(player, "You already own an equal or faster Smelt Speed pass!")
				return
			end
		end

		if pass.gamePassId > 0 then
			MarketplaceService:PromptGamePassPurchase(player, pass.gamePassId)
		elseif RunService:IsStudio() then
			ownedPassesByPlayer[player] = ownedPassesByPlayer[player] or {}
			ownedPassesByPlayer[player][pass.id] = true
			recomputeSmeltMult(player)
			remotes.NotifyToast:FireClient(player, string.format("[Studio Test] Granted %s! Set real ID in MonetizationConfig.luau for live.", pass.name))
		else
			remotes.NotifyToast:FireClient(player, "This GamePass is not configured yet.")
		end
	end)

	remotes.BuyCoinPack.OnServerEvent:Connect(function(player: Player, packId: any)
		if typeof(packId) ~= "string" then
			return
		end
		local pack = MonetizationConfig.GetPackById(packId)
		if not pack then
			return
		end
		if pack.productId > 0 then
			MarketplaceService:PromptProductPurchase(player, pack.productId)
		elseif RunService:IsStudio() then
			saharaServiceRef.AddCoins(player, pack.coins)
			remotes.NotifyToast:FireClient(player, string.format("[Studio Test] +%d Coins! Set real ID in MonetizationConfig.luau for live.", pack.coins))
		else
			remotes.NotifyToast:FireClient(player, "This Coin Pack is not configured yet.")
		end
	end)

	remotes.BuyRobuxBoost.OnServerEvent:Connect(function(player: Player, boostId: any)
		if typeof(boostId) ~= "string" then
			return
		end
		local boost = MonetizationConfig.GetBoostById(boostId)
		if not boost then
			return
		end
		-- Server-side cap guard: never charge Robux if boost is already at maxLevel
		if saharaServiceRef and saharaServiceRef.GetPlayerState then
			local st = saharaServiceRef.GetPlayerState(player)
			if st then
				local curLevel = if boost.id == "luck_boost" then st.robuxLuckLevel else st.robuxGlassPriceLevel
				if curLevel >= boost.maxLevel then
					remotes.NotifyToast:FireClient(player, string.format("%s is already maxed (Lv.%d/%d)!", boost.name, curLevel, boost.maxLevel))
					return
				end
			end
		end

		if boost.productId > 0 then
			MarketplaceService:PromptProductPurchase(player, boost.productId)
		elseif RunService:IsStudio() then
			if saharaServiceRef and saharaServiceRef.AddRobuxBoostLevel then
				saharaServiceRef.AddRobuxBoostLevel(player, boost.id)
			end
			remotes.NotifyToast:FireClient(player, string.format("[Studio Test] Upgraded %s! Set real ID in MonetizationConfig.luau for live.", boost.name))
		else
			remotes.NotifyToast:FireClient(player, "This Boost is not configured yet.")
		end
	end)
end

return MonetizationService
